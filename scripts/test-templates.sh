#!/bin/bash
# Assertions on the rendered chart templates.
# Requires helm, jq and yq (mikefarah v4). Run from the repository root.

set -uo pipefail

CHART=charts/yontrack
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

FAILED=0
CURRENT=""

test_case() {
    CURRENT="$1"
    echo "- $CURRENT"
}

fail() {
    echo "  FAILED: $1"
    FAILED=1
}

# Renders the chart with the given values file(s)/flags into $TMP/out.yaml. Stderr goes to $TMP/err.txt.
# A license key is set by default (the chart requires one); the given flags can override it.
render() {
    helm template ontrack "$CHART" --set ontrack.config.license.key=test-key "$@" > "$TMP/out.yaml" 2> "$TMP/err.txt"
}

# Renders the chart and fails the current test if the rendering does not succeed
render_ok() {
    if ! render "$@"; then
        fail "rendering failed: $(grep -i error "$TMP/err.txt")"
        return 1
    fi
}

# Renders the chart and fails the current test if the rendering does not fail with the given message
render_fails_with() {
    local message="$1"
    shift
    if render "$@"; then
        fail "rendering was expected to fail with: $message"
    elif ! grep -qF -- "$message" "$TMP/err.txt"; then
        fail "expected error '$message', got: $(grep -i error "$TMP/err.txt")"
    fi
}

# Runs a yq expression on the rendered manifests
manifests() {
    yq ea "$1" "$TMP/out.yaml"
}

# Runs a yq expression on the rendered manifests, printing compact JSON
manifests_json() {
    yq ea -o json -I0 "$1" "$TMP/out.yaml"
}

# Selectors of the Yontrack backend and UI workloads, and of the Yontrack container
ONTRACK='select(.kind == "Deployment" and .metadata.name == "ontrack-yontrack-chart")'
UI='select(.kind == "Deployment" and .metadata.name == "ontrack-yontrack-chart-ui")'
ONTRACK_CONTAINER="$ONTRACK | .spec.template.spec.containers[] | select(.name == \"yontrack-chart\")"

# Extracts the Keycloak realm JSON from the rendered manifests
realm() {
    manifests 'select(.kind == "ConfigMap" and (.metadata.name | test("-keycloak-settings$"))) | .data["ontrack.json"]'
}

# Checks that a jq expression evaluated on some JSON gives the expected value (compact JSON)
assert_json() {
    local json="$1" expression="$2" expected="$3" actual
    if ! actual=$(jq -c "$expression" <<< "$json" 2>&1); then
        fail "invalid JSON or expression '$expression': $actual"
    elif [ "$actual" != "$expected" ]; then
        fail "$expression: expected $expected, got $actual"
    fi
}

assert_equals() {
    local label="$1" actual="$2" expected="$3"
    if [ "$actual" != "$expected" ]; then
        fail "$label: expected '$expected', got '$actual'"
    fi
}

# Checks that a value matches an extended regular expression (anchored)
assert_matches() {
    local label="$1" actual="$2" pattern="$3"
    if ! [[ "$actual" =~ ^${pattern}$ ]]; then
        fail "$label: expected to match '$pattern', got '$actual'"
    fi
}

USERS="$TMP/users.yaml"
cat > "$USERS" <<'EOF'
auth:
  keycloak:
    settings:
      groups:
        - dast-admins
        - dast-readers
      users:
        - username: dast-admin
          email: dast-admin@example.com
          firstName: DAST
          lastName: Admin
          groups:
            - dast-admins
          passwordSecret:
            name: dast-users
            key: admin-password
        - username: dast-reader
          email: dast-reader@example.com
          firstName: DAST
          lastName: O"Reader
          groups:
            - dast-readers
            - dast-admins
          passwordSecret:
            name: dast-users
            key: reader-password
EOF

# Writes a variant of the users values, modified by a yq expression, and prints its path
# (--set on a list index would replace the whole list)
users_with() {
    yq "$1" "$USERS" > "$TMP/users-variant.yaml"
    echo "$TMP/users-variant.yaml"
}

LDAP="$TMP/ldap.yaml"
cat > "$LDAP" <<'EOF'
auth:
  keycloak:
    settings:
      admin:
        enabled: false
    ldap:
      enabled: true
EOF

echo "Keycloak users & groups"

test_case "Default realm has the admin user and no groups"
if render_ok; then
    R=$(realm)
    assert_json "$R" '.groups' '[]'
    assert_json "$R" '[.users[].username]' '["${KEYCLOAK_USER_ADMIN_USERNAME}"]'
    assert_json "$R" '.users[0].credentials' '[{"type":"password","value":"${KEYCLOAK_USER_ADMIN_PASSWORD}"}]'
    assert_equals "users job" "$(manifests 'select(.kind == "Job") | .metadata.name')" ""
fi

test_case "Declared groups and users are rendered in the realm, next to the admin"
if render_ok -f "$USERS"; then
    R=$(realm)
    assert_json "$R" '.groups' '[{"name":"dast-admins","path":"/dast-admins"},{"name":"dast-readers","path":"/dast-readers"}]'
    assert_json "$R" '[.users[].username]' '["${KEYCLOAK_USER_ADMIN_USERNAME}","dast-admin","dast-reader"]'
    assert_json "$R" '.users[1] | {email, firstName, lastName, enabled, emailVerified, groups}' \
        '{"email":"dast-admin@example.com","firstName":"DAST","lastName":"Admin","enabled":true,"emailVerified":true,"groups":["/dast-admins"]}'
    assert_json "$R" '.users[2].lastName' '"O\"Reader"'
    assert_json "$R" '.users[2].groups' '["/dast-readers","/dast-admins"]'
    assert_json "$R" '.users[1].credentials' '[{"type":"password","value":"${KEYCLOAK_USER_0_PASSWORD}"}]'
    assert_json "$R" '.users[2].credentials' '[{"type":"password","value":"${KEYCLOAK_USER_1_PASSWORD}"}]'
fi

test_case "User passwords are set on Keycloak from the secrets"
if render_ok -f "$USERS"; then
    assert_equals "password env" \
        "$(manifests 'select(.kind == "Deployment" and (.metadata.name | test("-keycloak$"))) | .spec.template.spec.containers[0].env[] | select(.name | test("^KEYCLOAK_USER_[0-9]+_PASSWORD$")) | [.name, .valueFrom.secretKeyRef.name, .valueFrom.secretKeyRef.key] | join(" ")')" \
        "KEYCLOAK_USER_0_PASSWORD dast-users admin-password
KEYCLOAK_USER_1_PASSWORD dast-users reader-password"
fi

test_case "Users only, without the admin"
if render_ok -f "$USERS" --set auth.keycloak.settings.admin.enabled=false; then
    assert_json "$(realm)" '[.users[].username]' '["dast-admin","dast-reader"]'
fi

test_case "Groups only"
if render_ok --set 'auth.keycloak.settings.groups={dast-admins}'; then
    assert_json "$(realm)" '.groups' '[{"name":"dast-admins","path":"/dast-admins"}]'
fi

test_case "Missing groups and users are added to an existing realm by a post-install/post-upgrade job"
if render_ok -f "$USERS"; then
    JOB='select(.kind == "Job" and (.metadata.name | test("-keycloak-users$")))'
    assert_equals "hook" "$(manifests "$JOB | .metadata.annotations[\"helm.sh/hook\"]")" "post-install,post-upgrade"
    assert_equals "password env" \
        "$(manifests "$JOB | .spec.template.spec.containers[0].env[] | select(.name | test(\"^KEYCLOAK_USER_[0-9]+_PASSWORD\$\")) | [.name, .valueFrom.secretKeyRef.name, .valueFrom.secretKeyRef.key] | join(\" \")")" \
        "KEYCLOAK_USER_0_PASSWORD dast-users admin-password
KEYCLOAK_USER_1_PASSWORD dast-users reader-password"
    IMPORT=$(manifests "$JOB | .spec.template.spec.containers[0].env[] | select(.name == \"KEYCLOAK_IMPORT\") | .value")
    assert_json "$IMPORT" '.ifResourceExists' '"SKIP"'
    assert_json "$IMPORT" '[.groups[].name]' '["dast-admins","dast-readers"]'
    assert_json "$IMPORT" '[.users[].username]' '["dast-admin","dast-reader"]'
    assert_json "$IMPORT" '.users[1].credentials[0].value' '"${KEYCLOAK_USER_1_PASSWORD}"'
    assert_equals "pod labels" "$(manifests "$JOB | .spec.template.metadata.labels // {} | keys | .[]")" ""
fi

test_case "Users and groups are not compatible with the LDAP"
render_fails_with "cannot be declared when the LDAP is enabled" -f "$USERS" -f "$LDAP"
render_fails_with "cannot be declared when the LDAP is enabled" -f "$LDAP" --set 'auth.keycloak.settings.groups={dast-admins}'

test_case "Users and groups need the provisioning of Keycloak"
render_fails_with "require auth.keycloak.settings.enabled" -f "$USERS" --set auth.keycloak.settings.enabled=false

test_case "A user must belong to declared groups"
render_fails_with "Keycloak user dast-admin: group unknown is not declared" -f "$(users_with '.auth.keycloak.settings.users[0].groups = ["unknown"]')"

test_case "A user needs a password secret"
render_fails_with "Keycloak user dast-admin: passwordSecret.key is required" -f "$(users_with 'del(.auth.keycloak.settings.users[0].passwordSecret.key)')"
render_fails_with "Keycloak user dast-admin: passwordSecret.name is required" -f "$(users_with '.auth.keycloak.settings.users[0].passwordSecret.name = ""')"
render_fails_with "Keycloak user dast-admin: passwordSecret.name is required" -f "$(users_with 'del(.auth.keycloak.settings.users[0].passwordSecret)')"

test_case "A user needs a complete profile"
for field in username email firstName lastName; do
    render_fails_with "Keycloak user #0: $field is required" -f "$(users_with ".auth.keycloak.settings.users[0].$field = \"\"")"
done

test_case "Usernames must be unique"
render_fails_with "Keycloak user dast-admin is declared more than once" -f "$(users_with '.auth.keycloak.settings.users[1].username = "dast-admin"')"

test_case "Group names must be valid"
render_fails_with "Keycloak group a/b: a group name must not be blank nor contain /" --set 'auth.keycloak.settings.groups={a/b}'

echo "Management port"

# Checks that nothing routes to the management port: no Ingress/HTTPRoute backend targets it,
# and the services carrying it are only reachable from inside the cluster.
assert_management_not_routed() {
    local port="$1"
    assert_equals "Ingress backends to the management port" \
        "$(manifests "select(.kind == \"Ingress\") | .. | select(tag == \"!!map\" and has(\"service\")) | .service | select(.port.number == $port or .port.name == \"mgt\" or (.name | test(\"-management\$\")))")" ""
    assert_equals "HTTPRoute" "$(manifests 'select(.kind == "HTTPRoute") | .metadata.name')" ""
    assert_equals "Services exposing the management port outside the cluster" \
        "$(manifests 'select(.kind == "Service" and .spec.type != "ClusterIP" and (.spec.ports[] | .targetPort == 8800)) | .metadata.name')" ""
}

test_case "The management port is never routed (shared service)"
if render_ok; then
    assert_management_not_routed 8800
fi

test_case "The management port is never routed (specific service)"
if render_ok --set management.service.specific=true --set management.service.port=9000; then
    assert_management_not_routed 9000
fi

MGT_SERVICE='select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart-management")'

test_case "The management service selects the backend pods"
if render_ok --set management.service.specific=true; then
    selector=$(manifests_json "$MGT_SERVICE | .spec.selector")
    pod_labels=$(manifests_json "$ONTRACK | .spec.template.metadata.labels")
    assert_json "$selector" 'length > 0' "true"
    # Every label of the selector must be carried by the backend pods
    assert_json "{\"selector\": $selector, \"pod\": $pod_labels}" '[.pod as $pod | .selector | to_entries[] | select($pod[.key] != .value)]' "[]"
    assert_equals "target port" "$(manifests "$MGT_SERVICE | .spec.ports[0].targetPort")" "8800"
    assert_equals "service name label" "$(manifests "$MGT_SERVICE | .metadata.labels[\"app.kubernetes.io/name\"]")" "yontrack-chart-mgt"
fi

test_case "The main service can be exposed when the management port has its own service"
if render_ok --set management.service.specific=true --set service.type=LoadBalancer; then
    assert_management_not_routed 8800
fi

test_case "The management port cannot share a non-ClusterIP service"
render_fails_with "management port must never be exposed outside the cluster" --set service.type=LoadBalancer
render_fails_with "management port must never be exposed outside the cluster" --set service.type=NodePort

test_case "The management service must be ClusterIP"
render_fails_with "management port must never be exposed outside the cluster" --set management.service.specific=true --set management.service.type=LoadBalancer

test_case "The management port cannot be the service port"
render_fails_with "management.service.port must be different from service.port" --set management.service.port=8080

echo "Ingress"

# Backend of an Ingress path, as pathType service:port
ingress_backend() {
    manifests "select(.kind == \"Ingress\") | .spec.rules[].http.paths[] | select(.path == \"$1\") | .pathType + \" \" + .backend.service.name + \":\" + (.backend.service.port.number | tostring)"
}

test_case "The backend APIs are routed to the Yontrack service"
if render_ok; then
    for path in /graphql /hook /rest/extension/audit-trail; do
        assert_equals "$path" "$(ingress_backend "$path")" "Prefix ontrack-yontrack-chart:8080"
    done
    assert_equals "/" "$(ingress_backend /)" "Prefix ontrack-yontrack-chart-ui:3000"
fi

test_case "Only the audit trail is routed under /rest"
if render_ok; then
    assert_equals "/rest paths outside the audit trail" \
        "$(manifests 'select(.kind == "Ingress") | .spec.rules[].http.paths[] | select(.path | test("^/rest") and (test("^/rest/extension/audit-trail(/|$)") | not)) | .path')" ""
fi

test_case "The backend APIs follow the service port"
if render_ok --set service.port=9090; then
    assert_equals "/rest/extension/audit-trail" "$(ingress_backend /rest/extension/audit-trail)" "Prefix ontrack-yontrack-chart:9090"
    assert_equals "/rest/extension/audit-trail/validation-runs" "$(ingress_backend /rest/extension/audit-trail/validation-runs)" "Prefix ontrack-yontrack-chart:9090"
fi

echo "Upload Ingress"

UPLOADS=ontrack-yontrack-chart-uploads
BACKEND_UPLOADS=/rest/extension/audit-trail/validation-runs
UI_UPLOADS=/api/protected/uploads/audit-trail/validation-runs

# yq selector of an Ingress by name
ingress_named() {
    echo "select(.kind == \"Ingress\" and .metadata.name == \"$1\")"
}

# Annotation of an Ingress
ingress_annotation() {
    manifests "$(ingress_named "$1") | .metadata.annotations[\"$2\"]"
}

# Paths of an Ingress, as path pathType service:port
ingress_paths() {
    manifests "$(ingress_named "$1") | .spec.rules[].http.paths[] | .path + \" \" + .pathType + \" \" + .backend.service.name + \":\" + (.backend.service.port.number | tostring)"
}

test_case "The upload paths have their own Ingress, with a body size following the default maximum size"
if render_ok; then
    assert_equals "upload paths" "$(ingress_paths "$UPLOADS")" \
        "$BACKEND_UPLOADS Prefix ontrack-yontrack-chart:8080
$UI_UPLOADS Prefix ontrack-yontrack-chart-ui:3000"
    assert_equals "body size" "$(ingress_annotation "$UPLOADS" nginx.ingress.kubernetes.io/proxy-body-size)" "51m"
    assert_equals "request buffering" "$(ingress_annotation "$UPLOADS" nginx.ingress.kubernetes.io/proxy-request-buffering)" "off"
fi

test_case "The upload body size follows the maximum size of an evidence file, plus 1 MB"
for case in 100MB:101m 1GB:1025m 512KB:2m 1048576B:2m 31457280:31m 10mb:11m; do
    if render_ok --set-string "auditTrail.storage.maxSize=${case%%:*}"; then
        assert_equals "body size for ${case%%:*}" "$(ingress_annotation "$UPLOADS" nginx.ingress.kubernetes.io/proxy-body-size)" "${case##*:}"
    fi
done

test_case "The upload body size follows a maximum size given as a number of bytes"
printf 'auditTrail:\n  storage:\n    maxSize: 104857600\n' > "$TMP/max-size.yaml"
if render_ok -f "$TMP/max-size.yaml"; then
    assert_equals "body size" "$(ingress_annotation "$UPLOADS" nginx.ingress.kubernetes.io/proxy-body-size)" "101m"
fi

test_case "The upload body size follows the maximum size of the bundled MinIO"
if render_ok --set auditTrail.minio.enabled=true --set auditTrail.storage.maxSize=10MB; then
    assert_equals "body size" "$(ingress_annotation "$UPLOADS" nginx.ingress.kubernetes.io/proxy-body-size)" "11m"
fi

test_case "The maximum size of an evidence file must be a size"
render_fails_with "auditTrail.storage.maxSize must be a size like 50MB" --set auditTrail.storage.maxSize=50Mo
render_fails_with "auditTrail.storage.maxSize must be a size like 50MB" --set auditTrail.storage.maxSize=-1MB

test_case "The upload annotations override the default ones, for other ingress controllers"
if render_ok --set-string 'ingress.uploads.annotations.nginx\.ingress\.kubernetes\.io/proxy-body-size=200m' \
    --set-string 'ingress.uploads.annotations.traefik\.ingress\.kubernetes\.io/router\.middlewares=yontrack-uploads@kubernetescrd'; then
    assert_equals "body size" "$(ingress_annotation "$UPLOADS" nginx.ingress.kubernetes.io/proxy-body-size)" "200m"
    assert_equals "extra annotation" "$(ingress_annotation "$UPLOADS" traefik.ingress.kubernetes.io/router.middlewares)" "yontrack-uploads@kubernetescrd"
    assert_equals "main body size" "$(ingress_annotation ontrack-yontrack-chart nginx.ingress.kubernetes.io/proxy-body-size)" "null"
fi

test_case "The upload Ingress shares the class, host, TLS and annotations of the main Ingress, except the certificate issuance"
if render_ok --set ingress.ingressClassName=nginx --set ingress.host=yontrack.example.com --set ingress.tls.secretName=yontrack-tls \
    --set-string 'ingress.annotations.nginx\.ingress\.kubernetes\.io/whitelist-source-range=10.0.0.0/8' \
    --set-string 'ingress.annotations.nginx\.ingress\.kubernetes\.io/proxy-body-size=8m' \
    --set-string 'ingress.annotations.cert-manager\.io/cluster-issuer=letsencrypt' \
    --set-string 'ingress.annotations.kubernetes\.io/tls-acme=true'; then
    INGRESS_SPEC='.spec.ingressClassName + " " + .spec.rules[0].host + " " + (.spec.tls | to_json(0))'
    assert_equals "class, host & TLS" \
        "$(manifests "$(ingress_named "$UPLOADS") | $INGRESS_SPEC")" \
        "$(manifests "$(ingress_named ontrack-yontrack-chart) | $INGRESS_SPEC")"
    assert_equals "upload annotations" "$(manifests "$(ingress_named "$UPLOADS") | .metadata.annotations | to_entries | map(.key + \"=\" + .value) | sort | join(\" \")")" \
        "nginx.ingress.kubernetes.io/proxy-body-size=51m nginx.ingress.kubernetes.io/proxy-request-buffering=off nginx.ingress.kubernetes.io/whitelist-source-range=10.0.0.0/8"
    assert_equals "main body size" "$(ingress_annotation ontrack-yontrack-chart nginx.ingress.kubernetes.io/proxy-body-size)" "8m"
fi

test_case "The upload Ingress can be disabled, the upload paths being then served by the main Ingress"
if render_ok --set ingress.uploads.enabled=false; then
    assert_equals "Ingresses" "$(manifests '[select(.kind == "Ingress") | .metadata.name] | join(" ")')" "ontrack-yontrack-chart"
fi

test_case "The main Ingress keeps the default body size"
if render_ok; then
    assert_equals "main annotations" "$(manifests "$(ingress_named ontrack-yontrack-chart) | .metadata.annotations | to_json(0)")" "null"
    assert_equals "main paths" "$(ingress_paths ontrack-yontrack-chart | cut -d' ' -f1 | tr '\n' ' ')" \
        "/keycloak /graphql /hook /rest/extension/audit-trail / "
fi

echo "Elasticsearch"

# Environment variables of the Yontrack container whose name matches a regex, as NAME=value (or NAME=secret:key)
ontrack_env() {
    manifests "$ONTRACK_CONTAINER | .env[] | select(.name | test(\"$1\")) | .name + \"=\" + (.value // (.valueFrom.secretKeyRef.name + \":\" + .valueFrom.secretKeyRef.key))"
}

test_case "No Elasticsearch by default"
if render_ok; then
    assert_equals "Elasticsearch resources" "$(manifests 'select(.metadata.name | test("elasticsearch")) | .kind + "/" + .metadata.name')" ""
    assert_equals "Elasticsearch init containers" "$(manifests "$ONTRACK | .spec.template.spec.initContainers[]?.name | select(test(\"elasticsearch\"))")" ""
    assert_equals "Elasticsearch env" "$(ontrack_env 'ELASTIC')" ""
fi

test_case "Metrics export to Elasticsearch"
if render_ok --set elasticsearch.metrics.enabled=true --set elasticsearch.uris=https://es:9200 --set elasticsearch.username=yontrack --set elasticsearch.existingSecret=es-secret; then
    assert_equals "Elasticsearch env" "$(ontrack_env 'ELASTIC' | sort | tr '\n' ' ')" \
        "ONTRACK_EXTENSION_ELASTIC_METRICS_ENABLED=true ONTRACK_EXTENSION_ELASTIC_METRICS_INDEX_NAME=ontrack_metrics SPRING_ELASTICSEARCH_PASSWORD=es-secret:password SPRING_ELASTICSEARCH_URIS=https://es:9200 SPRING_ELASTICSEARCH_USERNAME=yontrack "
    assert_equals "Elasticsearch resources" "$(manifests 'select(.metadata.name | test("elasticsearch")) | .kind + "/" + .metadata.name')" ""
fi

test_case "Metrics export to Elasticsearch without credentials"
if render_ok --set elasticsearch.metrics.enabled=true --set elasticsearch.uris=https://es:9200; then
    assert_equals "Elasticsearch env" "$(ontrack_env 'ELASTIC' | sort | tr '\n' ' ')" \
        "ONTRACK_EXTENSION_ELASTIC_METRICS_ENABLED=true ONTRACK_EXTENSION_ELASTIC_METRICS_INDEX_NAME=ontrack_metrics SPRING_ELASTICSEARCH_URIS=https://es:9200 "
fi

test_case "Metrics export to Elasticsearch needs the URIs"
render_fails_with "elasticsearch.uris is required when elasticsearch.metrics.enabled is true" --set elasticsearch.metrics.enabled=true

test_case "Elasticsearch is no longer bundled"
render_fails_with "elasticsearch.enabled is no longer supported" --set elasticsearch.enabled=true

echo "Audit trail storage"

STORAGE_ENV='AUDITTRAIL_STORAGE'
MINIO=ontrack-yontrack-chart-minio

# Names of the resources of the bundled MinIO, as Kind/name
minio_resources() {
    yq e 'select(.metadata.name | test("-minio")) | .kind + "/" + .metadata.name' "$TMP/out.yaml" | grep -v '^---$' | sort | tr '\n' ' '
}

test_case "No audit trail storage by default"
if render_ok; then
    assert_equals "Storage env" "$(ontrack_env "$STORAGE_ENV")" ""
    assert_equals "MinIO resources" "$(minio_resources)" ""
fi

test_case "External audit trail storage"
if render_ok \
    --set auditTrail.storage.endpoint=https://fra1.digitaloceanspaces.com \
    --set auditTrail.storage.bucket=evidence \
    --set auditTrail.storage.region=fra1 \
    --set auditTrail.storage.maxSize=100MB \
    --set auditTrail.storage.existingSecret=spaces; then
    assert_equals "Storage env" "$(ontrack_env "$STORAGE_ENV" | sort | tr '\n' ' ')" \
        "ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ACCESSKEY=spaces:accessKey ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_BUCKET=evidence ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ENDPOINT=https://fra1.digitaloceanspaces.com ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_MAXSIZE=100MB ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_PATHSTYLE=false ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_REGION=fra1 ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_SECRETKEY=spaces:secretKey "
    assert_equals "MinIO resources" "$(minio_resources)" ""
fi

test_case "External audit trail storage with custom secret keys and path style"
if render_ok \
    --set auditTrail.storage.endpoint=http://s3.local:9000 \
    --set auditTrail.storage.bucket=evidence \
    --set auditTrail.storage.pathStyle=true \
    --set auditTrail.storage.existingSecret=s3 \
    --set auditTrail.storage.accessKeyKey=AWS_ACCESS_KEY_ID \
    --set auditTrail.storage.secretKeyKey=AWS_SECRET_ACCESS_KEY; then
    assert_equals "Storage env" "$(ontrack_env "$STORAGE_ENV" | sort | tr '\n' ' ')" \
        "ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ACCESSKEY=s3:AWS_ACCESS_KEY_ID ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_BUCKET=evidence ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ENDPOINT=http://s3.local:9000 ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_PATHSTYLE=true ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_REGION=us-east-1 ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_SECRETKEY=s3:AWS_SECRET_ACCESS_KEY "
fi

test_case "External audit trail storage needs a bucket and a secret"
render_fails_with "auditTrail.storage.bucket is required" \
    --set auditTrail.storage.endpoint=http://s3.local:9000 --set auditTrail.storage.existingSecret=s3
render_fails_with "auditTrail.storage.existingSecret is required" \
    --set auditTrail.storage.endpoint=http://s3.local:9000 --set auditTrail.storage.bucket=evidence

# Value of an env variable of the bundled MinIO container, or its secret reference
minio_env() {
    manifests "select(.kind == \"StatefulSet\" and .metadata.name == \"$MINIO\") | .spec.template.spec.containers[0].env[] | select(.name == \"$1\") | .value // (.valueFrom.secretKeyRef.name + \":\" + .valueFrom.secretKeyRef.key)"
}

test_case "Bundled MinIO for the audit trail storage"
if render_ok --set auditTrail.minio.enabled=true; then
    assert_equals "MinIO resources" "$(minio_resources)" \
        "ConfigMap/$MINIO PersistentVolumeClaim/$MINIO Secret/$MINIO Service/$MINIO StatefulSet/$MINIO "
    assert_equals "Storage env" "$(ontrack_env "$STORAGE_ENV" | sort | tr '\n' ' ')" \
        "ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ACCESSKEY=$MINIO:rootUser ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_BUCKET=yontrack-audit-trail ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ENDPOINT=http://$MINIO:9000 ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_PATHSTYLE=true ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_REGION=us-east-1 ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_SECRETKEY=$MINIO:rootPassword "
    assert_equals "MinIO credentials" \
        "$(manifests "select(.kind == \"Secret\" and .metadata.name == \"$MINIO\") | .data | keys | sort | join(\",\")")" "rootPassword,rootUser"
    assert_equals "MinIO root user" "$(minio_env MINIO_ROOT_USER)" "$MINIO:rootUser"
    assert_equals "MinIO root password" "$(minio_env MINIO_ROOT_PASSWORD)" "$MINIO:rootPassword"
    assert_equals "MinIO bucket" "$(minio_env YONTRACK_MINIO_BUCKET)" "yontrack-audit-trail"
    assert_equals "MinIO volume" \
        "$(manifests "select(.kind == \"StatefulSet\" and .metadata.name == \"$MINIO\") | .spec.template.spec.volumes[] | select(.persistentVolumeClaim) | .persistentVolumeClaim.claimName")" "$MINIO"
fi

test_case "Bundled MinIO with an existing secret"
if render_ok --set auditTrail.minio.enabled=true --set auditTrail.minio.existingSecret=minio-root \
    --set auditTrail.minio.rootUserKey=user --set auditTrail.minio.rootPasswordKey=password; then
    assert_equals "MinIO resources" "$(minio_resources)" \
        "ConfigMap/$MINIO PersistentVolumeClaim/$MINIO Service/$MINIO StatefulSet/$MINIO "
    assert_equals "Storage credentials" "$(ontrack_env "${STORAGE_ENV}_(ACCESS|SECRET)KEY" | sort | tr '\n' ' ')" \
        "ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ACCESSKEY=minio-root:user ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_SECRETKEY=minio-root:password "
    assert_equals "MinIO root user" "$(minio_env MINIO_ROOT_USER)" "minio-root:user"
    assert_equals "MinIO root password" "$(minio_env MINIO_ROOT_PASSWORD)" "minio-root:password"
fi

test_case "Bundled MinIO with its own bucket and a maximum size"
if render_ok --set auditTrail.minio.enabled=true --set auditTrail.minio.bucket=other --set auditTrail.storage.maxSize=10MB; then
    assert_equals "Storage env" "$(ontrack_env "${STORAGE_ENV}_(BUCKET|MAXSIZE)" | sort | tr '\n' ' ')" \
        "ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_BUCKET=other ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_MAXSIZE=10MB "
    assert_equals "MinIO bucket" "$(minio_env YONTRACK_MINIO_BUCKET)" "other"
fi

test_case "Bundled MinIO cannot be mixed with an external storage"
render_fails_with "auditTrail.minio.enabled cannot be combined with auditTrail.storage.endpoint" \
    --set auditTrail.minio.enabled=true --set auditTrail.storage.endpoint=https://s3.example \
    --set auditTrail.storage.bucket=evidence --set auditTrail.storage.existingSecret=s3
render_fails_with "auditTrail.storage.bucket cannot be set with the bundled MinIO" \
    --set auditTrail.minio.enabled=true --set auditTrail.storage.bucket=evidence
render_fails_with "auditTrail.storage.existingSecret cannot be set with the bundled MinIO" \
    --set auditTrail.minio.enabled=true --set auditTrail.storage.existingSecret=s3

echo "Audit trail instance key"

EXTERNAL_KEY_STORE=(
    --set ontrack.config.key_store=secret
    --set ontrack.config.secret_key_store.external.enabled=true
    --set ontrack.config.secret_key_store.external.store.path=yontrack/dev/demo
    --set ontrack.config.secret_key_store.external.store.key=yontrackEncryptionKey
)

# Entries of the key store ExternalSecret, as secretKey=path:property:decodingStrategy
key_store_entries() {
    manifests 'select(.kind == "ExternalSecret" and .metadata.name == "ontrack-ontrack-encryption-key") | .spec.data[] | .secretKey + "=" + .remoteRef.key + ":" + .remoteRef.property + ":" + .remoteRef.decodingStrategy' | tr '\n' ' '
}

test_case "The instance key is not mapped by default"
if render_ok "${EXTERNAL_KEY_STORE[@]}"; then
    assert_equals "Key store entries" "$(key_store_entries)" \
        "net.nemerosa.ontrack.security.EncryptionServiceImpl.encryption=yontrack/dev/demo:yontrackEncryptionKey:Base64 "
fi

test_case "The instance key is mapped from the path of the encryption key by default"
if render_ok "${EXTERNAL_KEY_STORE[@]}" \
    --set ontrack.config.secret_key_store.external.auditTrail.key=yontrackAuditTrailKey; then
    assert_equals "Key store entries" "$(key_store_entries)" \
        "net.nemerosa.ontrack.security.EncryptionServiceImpl.encryption=yontrack/dev/demo:yontrackEncryptionKey:Base64 audit-trail.ed25519=yontrack/dev/demo:yontrackAuditTrailKey:None "
fi

test_case "The instance key is mapped from its own path, with its own decoding"
if render_ok "${EXTERNAL_KEY_STORE[@]}" \
    --set ontrack.config.secret_key_store.external.auditTrail.key=key \
    --set ontrack.config.secret_key_store.external.auditTrail.path=yontrack/dev/audit-trail \
    --set ontrack.config.secret_key_store.external.auditTrail.decodingStrategy=Base64; then
    assert_equals "Key store entries" "$(key_store_entries)" \
        "net.nemerosa.ontrack.security.EncryptionServiceImpl.encryption=yontrack/dev/demo:yontrackEncryptionKey:Base64 audit-trail.ed25519=yontrack/dev/audit-trail:key:Base64 "
fi

echo "Probes"

# Settings of a probe of the Yontrack container, as initialDelaySeconds/periodSeconds/timeoutSeconds/failureThreshold
ontrack_probe() {
    manifests "$ONTRACK_CONTAINER | .$1 | [.initialDelaySeconds, .periodSeconds, .timeoutSeconds, .failureThreshold] | join(\"/\")"
}

test_case "Default probes leave enough time for the first start"
if render_ok; then
    assert_equals "startup probe" "$(ontrack_probe startupProbe)" "30/10/5/36"
    assert_equals "liveness probe" "$(ontrack_probe livenessProbe)" "60/60/5/3"
    assert_equals "readiness probe" "$(ontrack_probe readinessProbe)" "60/60/5/3"
fi

test_case "Probes are configurable"
if render_ok \
    --set ontrack.probes.startup.initialDelaySeconds=1 --set ontrack.probes.startup.periodSeconds=2 \
    --set ontrack.probes.startup.timeoutSeconds=3 --set ontrack.probes.startup.failureThreshold=4 \
    --set ontrack.probes.liveness.initialDelaySeconds=5 --set ontrack.probes.liveness.periodSeconds=6 \
    --set ontrack.probes.liveness.timeoutSeconds=7 --set ontrack.probes.liveness.failureThreshold=8 \
    --set ontrack.probes.readiness.initialDelaySeconds=9 --set ontrack.probes.readiness.periodSeconds=10 \
    --set ontrack.probes.readiness.timeoutSeconds=11 --set ontrack.probes.readiness.failureThreshold=12; then
    assert_equals "startup probe" "$(ontrack_probe startupProbe)" "1/2/3/4"
    assert_equals "liveness probe" "$(ontrack_probe livenessProbe)" "5/6/7/8"
    assert_equals "readiness probe" "$(ontrack_probe readinessProbe)" "9/10/11/12"
fi

echo "Upgrades"

ZDU=(--set ontrack.zeroDowntimeUpgrades=true)
ROLLING='{"type":"RollingUpdate","rollingUpdate":{"maxSurge":1,"maxUnavailable":0}}'

# Data volume of the Yontrack backend, as compact JSON
ontrack_data_volume() {
    manifests_json "$ONTRACK | .spec.template.spec.volumes[] | select(.name == \"ontrack\")"
}

# Kind/name of the PVCs of the Yontrack backend
ontrack_pvc() {
    manifests 'select(.kind == "PersistentVolumeClaim" and .metadata.name == "ontrack-yontrack-chart") | .kind + "/" + .metadata.name'
}

test_case "By default, the backend is a Deployment recreated on upgrade, with its data PVC"
if render_ok; then
    assert_equals "StatefulSet" "$(manifests 'select(.kind == "StatefulSet" and .metadata.name == "ontrack-yontrack-chart") | .metadata.name')" ""
    assert_equals "strategy" "$(manifests_json "$ONTRACK | .spec.strategy")" '{"type":"Recreate"}'
    assert_equals "data volume" "$(ontrack_data_volume)" '{"name":"ontrack","persistentVolumeClaim":{"claimName":"ontrack-yontrack-chart"}}'
    assert_equals "PVC" "$(ontrack_pvc)" "PersistentVolumeClaim/ontrack-yontrack-chart"
    assert_equals "preStop" "$(manifests_json "$ONTRACK_CONTAINER | .lifecycle")" "null"
    assert_equals "termination grace period" "$(manifests "$ONTRACK | .spec.template.spec.terminationGracePeriodSeconds")" "null"
    assert_equals "readiness success threshold" "$(manifests "$ONTRACK_CONTAINER | .readinessProbe.successThreshold")" "null"
fi

test_case "By default, the data volume is an emptyDir without persistence"
if render_ok --set ontrack.persistence.enabled=false; then
    assert_equals "data volume" "$(ontrack_data_volume)" '{"name":"ontrack","emptyDir":{}}'
    assert_equals "PVC" "$(ontrack_pvc)" ""
fi

test_case "Zero-downtime upgrades: rolling update with a surge"
if render_ok "${ZDU[@]}"; then
    assert_equals "strategy" "$(manifests_json "$ONTRACK | .spec.strategy")" "$ROLLING"
fi

test_case "Zero-downtime upgrades: generic ephemeral data volume, whatever the persistence"
for enabled in true false; do
    if render_ok "${ZDU[@]}" --set ontrack.persistence.enabled=$enabled; then
        assert_equals "data volume" "$(ontrack_data_volume)" \
            '{"name":"ontrack","ephemeral":{"volumeClaimTemplate":{"spec":{"accessModes":["ReadWriteOnce"],"resources":{"requests":{"storage":"5Gi"}}}}}}'
        assert_equals "PVC" "$(ontrack_pvc)" ""
    fi
done

test_case "Zero-downtime upgrades: the ephemeral data volume follows the persistence size and storage class"
if render_ok "${ZDU[@]}" --set ontrack.persistence.size=20Gi --set ontrack.persistence.storageClass=fast; then
    assert_equals "data volume" "$(ontrack_data_volume)" \
        '{"name":"ontrack","ephemeral":{"volumeClaimTemplate":{"spec":{"accessModes":["ReadWriteOnce"],"resources":{"requests":{"storage":"20Gi"}},"storageClassName":"fast"}}}}'
fi

test_case "Zero-downtime upgrades: emptyDir data volume when generic ephemeral volumes are disabled"
if render_ok "${ZDU[@]}" --set ontrack.persistence.ephemeral.enabled=false --set ontrack.persistence.size=8Gi; then
    assert_equals "data volume" "$(ontrack_data_volume)" '{"name":"ontrack","emptyDir":{"sizeLimit":"8Gi"}}'
    assert_equals "ephemeral storage request" "$(manifests "$ONTRACK_CONTAINER | .resources.requests[\"ephemeral-storage\"]")" "8Gi"
    assert_equals "CPU request" "$(manifests "$ONTRACK_CONTAINER | .resources.requests.cpu")" "800m"
fi

test_case "Zero-downtime upgrades: no ephemeral storage request with a generic ephemeral volume"
if render_ok "${ZDU[@]}"; then
    assert_equals "ephemeral storage request" "$(manifests "$ONTRACK_CONTAINER | .resources.requests[\"ephemeral-storage\"]")" "null"
fi

test_case "Zero-downtime upgrades: fast readiness, startup and liveness probes unchanged"
if render_ok "${ZDU[@]}"; then
    assert_equals "startup probe" "$(ontrack_probe startupProbe)" "30/10/5/36"
    assert_equals "liveness probe" "$(ontrack_probe livenessProbe)" "60/60/5/3"
    assert_equals "readiness probe" "$(ontrack_probe readinessProbe)" "0/5/5/2"
    assert_equals "readiness success threshold" "$(manifests "$ONTRACK_CONTAINER | .readinessProbe.successThreshold")" "1"
fi

test_case "Zero-downtime upgrades: fast readiness without readiness settings"
if render_ok "${ZDU[@]}" --set ontrack.probes.readiness=null; then
    assert_equals "readiness probe" "$(ontrack_probe readinessProbe)" "0/5/5/2"
fi

test_case "Zero-downtime upgrades: the storage class of the ephemeral data volume can disable dynamic provisioning"
if render_ok "${ZDU[@]}" --set ontrack.persistence.storageClass=-; then
    assert_equals "storage class" "$(manifests_json "$ONTRACK | .spec.template.spec.volumes[] | select(.name == \"ontrack\") | .ephemeral.volumeClaimTemplate.spec.storageClassName")" '""'
fi

test_case "Zero-downtime upgrades: endpoints are withdrawn before the shutdown"
if render_ok "${ZDU[@]}"; then
    assert_equals "preStop" "$(manifests_json "$ONTRACK_CONTAINER | .lifecycle")" '{"preStop":{"exec":{"command":["sleep","10"]}}}'
    assert_equals "termination grace period" "$(manifests "$ONTRACK | .spec.template.spec.terminationGracePeriodSeconds")" "60"
fi

test_case "Zero-downtime upgrades need a key store outside the data volume"
render_fails_with "ontrack.zeroDowntimeUpgrades requires ontrack.config.key_store to be jdbc or secret" "${ZDU[@]}" --set ontrack.config.key_store=file
for store in jdbc secret; do
    render_ok "${ZDU[@]}" --set ontrack.config.key_store=$store
done

test_case "By default, the UI keeps its strategy and probes"
if render_ok; then
    assert_equals "strategy" "$(manifests_json "$UI | .spec.strategy")" "null"
    assert_equals "readiness period" "$(manifests "$UI | .spec.template.spec.containers[0].readinessProbe.periodSeconds")" "20"
    assert_equals "preStop" "$(manifests_json "$UI | .spec.template.spec.containers[0].lifecycle")" "null"
fi

test_case "Zero-downtime upgrades: rolling update and fast readiness for the UI"
if render_ok "${ZDU[@]}"; then
    assert_equals "strategy" "$(manifests_json "$UI | .spec.strategy")" "$ROLLING"
    assert_equals "readiness period" "$(manifests "$UI | .spec.template.spec.containers[0].readinessProbe.periodSeconds")" "5"
fi

test_case "Zero-downtime upgrades: the UI endpoints are withdrawn before the shutdown"
if render_ok "${ZDU[@]}"; then
    assert_equals "preStop" "$(manifests_json "$UI | .spec.template.spec.containers[0].lifecycle")" '{"preStop":{"exec":{"command":["sleep","10"]}}}'
fi

echo "Contract migrations"

CONTRACT_JOB='select(.kind == "Job" and .metadata.name == "ontrack-yontrack-chart-contract-migrations")'
CONTRACT_POD="$CONTRACT_JOB | .spec.template"
CONTRACT_CONTAINER="$CONTRACT_POD | .spec.containers[] | select(.name == \"yontrack-chart\")"
ONTRACK_SERVICE='select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart")'
SYNC_WAVE='.metadata.annotations["argocd.argoproj.io/sync-wave"]'

# Environment variable of a container, as NAME=value
container_env() {
    manifests "$1 | .env[] | select(.name == \"$2\") | .name + \"=\" + .value"
}

test_case "By default, the contract migrations run at startup: no hook Job, no deferred mode, no sync waves"
if render_ok; then
    assert_equals "Job" "$(manifests "$CONTRACT_JOB | .metadata.name")" ""
    assert_equals "contract migrations mode" "$(container_env "$ONTRACK_CONTAINER" ONTRACK_CONFIG_DATABASE_CONTRACTMIGRATIONS)" ""
    assert_equals "backend wave" "$(manifests "$ONTRACK | $SYNC_WAVE")" "null"
    assert_equals "service wave" "$(manifests "$ONTRACK_SERVICE | $SYNC_WAVE")" "null"
    assert_equals "UI wave" "$(manifests "$UI | $SYNC_WAVE")" "null"
fi

test_case "Zero-downtime upgrades: the backend defers the contract migrations"
if render_ok "${ZDU[@]}"; then
    assert_equals "contract migrations mode" "$(container_env "$ONTRACK_CONTAINER" ONTRACK_CONFIG_DATABASE_CONTRACTMIGRATIONS)" \
        "ONTRACK_CONFIG_DATABASE_CONTRACTMIGRATIONS=deferred"
    assert_equals "run and exit" "$(container_env "$ONTRACK_CONTAINER" ONTRACK_CONFIG_DATABASE_RUNCONTRACTANDEXIT)" ""
fi

test_case "Zero-downtime upgrades: the contract migrations Job is a Helm and an ArgoCD post-upgrade hook"
if render_ok "${ZDU[@]}"; then
    assert_equals "annotations" "$(manifests_json "$CONTRACT_JOB | .metadata.annotations")" \
        '{"helm.sh/hook":"post-install,post-upgrade","helm.sh/hook-weight":"10","helm.sh/hook-delete-policy":"before-hook-creation,hook-succeeded","argocd.argoproj.io/hook":"PostSync","argocd.argoproj.io/hook-delete-policy":"BeforeHookCreation,HookSucceeded","argocd.argoproj.io/sync-wave":"2"}'
fi

test_case "Zero-downtime upgrades: the contract migrations Job runs once and exits"
if render_ok "${ZDU[@]}"; then
    assert_equals "backoff limit" "$(manifests "$CONTRACT_JOB | .spec.backoffLimit")" "0"
    assert_equals "deadline" "$(manifests "$CONTRACT_JOB | .spec.activeDeadlineSeconds")" "600"
    assert_equals "restart policy" "$(manifests "$CONTRACT_POD | .spec.restartPolicy")" "Never"
    assert_equals "containers" "$(manifests "$CONTRACT_POD | .spec.containers | length")" "1"
    assert_equals "run and exit" "$(container_env "$CONTRACT_CONTAINER" ONTRACK_CONFIG_DATABASE_RUNCONTRACTANDEXIT)" \
        "ONTRACK_CONFIG_DATABASE_RUNCONTRACTANDEXIT=true"
    assert_equals "image" "$(manifests "$CONTRACT_CONTAINER | .image")" "$(manifests "$ONTRACK_CONTAINER | .image")"
    assert_equals "data volume" "$(manifests_json "$CONTRACT_POD | .spec.volumes[] | select(.name == \"ontrack\")")" '{"name":"ontrack","emptyDir":{}}'
    assert_equals "probes" "$(manifests_json "$CONTRACT_CONTAINER | [.startupProbe, .livenessProbe, .readinessProbe, .lifecycle]")" "[null,null,null,null]"
fi

test_case "Zero-downtime upgrades: the deadline of the contract migrations Job is configurable"
if render_ok "${ZDU[@]}" --set ontrack.contractMigrations.activeDeadlineSeconds=1800; then
    assert_equals "deadline" "$(manifests "$CONTRACT_JOB | .spec.activeDeadlineSeconds")" "1800"
fi

test_case "Zero-downtime upgrades: the contract migrations Job has the image, environment, database and secrets of the backend"
WIRING=(
    --set image.tag=6.0.42
    --set ontrack.config.key_store=secret
    --set ontrack.casc.enabled=true --set ontrack.casc.map=casc-map --set ontrack.casc.secret=casc-secret
    --set 'ontrack.casc.secrets.names={secret-a,secret-b}'
    --set ontrack.application_yaml=x
    --set postgresql.local=false --set postgresql.postgresqlUrl=jdbc:postgresql://db/yontrack
    --set 'ontrack.extraConfig.secrets={extra-secret}' --set 'ontrack.extraConfig.configmaps={extra-cm}'
    --set ontrack.envMap.FOO=bar
    --set 'ontrack.env[0].name=JAVA_TOOL_OPTIONS' --set 'ontrack.env[0].value=-Xmx1g'
    --set 'extraContainers[0].name=sidecar' --set 'extraContainers[0].image=busybox'
    --set nodeSelector.pool=yontrack --set 'tolerations[0].key=dedicated'
    --set serviceAccount.create=true
)
if render_ok "${ZDU[@]}" "${WIRING[@]}"; then
    assert_equals "image" "$(manifests "$CONTRACT_CONTAINER | .image")" "yontrack/yontrack:6.0.42"
    assert_equals "env" "$(manifests_json "$CONTRACT_CONTAINER | [.env[] | select(.name != \"ONTRACK_CONFIG_DATABASE_RUNCONTRACTANDEXIT\")]")" \
        "$(manifests_json "$ONTRACK_CONTAINER | .env")"
    assert_equals "env from" "$(manifests_json "$CONTRACT_CONTAINER | .envFrom")" "$(manifests_json "$ONTRACK_CONTAINER | .envFrom")"
    assert_equals "volume mounts" "$(manifests_json "$CONTRACT_CONTAINER | .volumeMounts")" "$(manifests_json "$ONTRACK_CONTAINER | .volumeMounts")"
    assert_equals "volumes" "$(manifests_json "$CONTRACT_POD | [.spec.volumes[] | select(.name != \"ontrack\")]")" \
        "$(manifests_json "$ONTRACK | [.spec.template.spec.volumes[] | select(.name != \"ontrack\")]")"
    for field in serviceAccountName securityContext nodeSelector tolerations; do
        assert_equals "$field" "$(manifests_json "$CONTRACT_POD | .spec.$field")" "$(manifests_json "$ONTRACK | .spec.template.spec.$field")"
    done
    assert_equals "containers" "$(manifests "$CONTRACT_POD | [.spec.containers[].name] | join(\",\")")" "yontrack-chart"
fi

test_case "Zero-downtime upgrades: the pod of the contract migrations Job is not behind the backend services"
if render_ok "${ZDU[@]}" --set management.service.specific=true; then
    POD_LABELS=$(manifests_json "$CONTRACT_POD | .metadata.labels")
    [ -n "$POD_LABELS" ] || fail "no Job pod"
    for service in ontrack-yontrack-chart ontrack-yontrack-chart-management; do
        SELECTOR=$(manifests_json "select(.kind == \"Service\" and .metadata.name == \"$service\") | .spec.selector")
        if [ -n "$SELECTOR" ] && [ "$(jq -n --argjson s "$SELECTOR" --argjson l "$POD_LABELS" '$s | to_entries | all(. as $e | $l[$e.key] == $e.value)')" = "true" ]; then
            fail "the Job pod ($POD_LABELS) is selected by the $service service ($SELECTOR)"
        fi
    done
fi

test_case "Zero-downtime upgrades: ArgoCD rolls out the backend, then the UI, then runs the contract migrations"
if render_ok "${ZDU[@]}" --set service.annotations.team=yontrack; then
    assert_equals "backend wave" "$(manifests "$ONTRACK | $SYNC_WAVE")" "0"
    assert_equals "service wave" "$(manifests "$ONTRACK_SERVICE | $SYNC_WAVE")" "0"
    assert_equals "service annotations" "$(manifests "$ONTRACK_SERVICE | .metadata.annotations.team")" "yontrack"
    assert_equals "UI wave" "$(manifests "$UI | $SYNC_WAVE")" "1"
    assert_equals "Job wave" "$(manifests "$CONTRACT_JOB | $SYNC_WAVE")" "2"
fi

test_case "The service annotations are kept by default"
if render_ok --set service.annotations.team=yontrack; then
    assert_equals "service annotations" "$(manifests_json "$ONTRACK_SERVICE | .metadata.annotations")" '{"team":"yontrack"}'
fi

echo "Database connections"

test_case "The backend pool size is set in the backend and in the contract migrations Job (#167)"
if render_ok "${ZDU[@]}" --set ontrack.database.poolSize=25; then
    assert_equals "backend" "$(container_env "$ONTRACK_CONTAINER" SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE)" \
        "SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE=25"
    assert_equals "Job" "$(container_env "$CONTRACT_CONTAINER" SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE)" \
        "SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE=25"
fi

test_case "The backend pool size is 30 by default (#167)"
if render_ok; then
    assert_equals "backend" "$(container_env "$ONTRACK_CONTAINER" SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE)" \
        "SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE=30"
fi

test_case "The backend pool size can still be set in ontrack.envMap, without a duplicate variable (#167)"
if render_ok --set ontrack.envMap.SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE=45; then
    assert_equals "backend" "$(container_env "$ONTRACK_CONTAINER" SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE)" \
        "SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE=45"
fi

test_case "The backend pool size can still be set in ontrack.env, without a duplicate variable (#167)"
if render_ok --set 'ontrack.env[0].name=SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE' --set 'ontrack.env[0].value=45'; then
    assert_equals "backend" "$(container_env "$ONTRACK_CONTAINER" SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE)" \
        "SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE=45"
fi

test_case "A null ontrack.envMap still renders (#167)"
render_ok --set ontrack.envMap=null

test_case "Zero-downtime upgrades: the bundled Postgres has room for two backends and the hook Job by default (#167)"
render_ok "${ZDU[@]}"

test_case "Zero-downtime upgrades: a budget above postgresql.maxConnections fails the render (#167)"
render_fails_with "the backends need up to 160 (2 backends × 50 + hook Job 50 + 10), above postgresql.maxConnections (150)" \
    "${ZDU[@]}" --set ontrack.database.poolSize=50

test_case "Zero-downtime upgrades: a budget equal to postgresql.maxConnections renders (#167)"
render_ok "${ZDU[@]}" --set ontrack.database.poolSize=50 --set postgresql.maxConnections=160

test_case "Default mode: a budget above postgresql.maxConnections fails the render (#167)"
render_fails_with "the backends need up to 160 (1 backend × 150 + 10), above postgresql.maxConnections (150)" \
    --set ontrack.database.poolSize=150

test_case "External Postgres: no check on the connections (#167)"
render_ok "${ZDU[@]}" --set ontrack.database.poolSize=500 \
    --set postgresql.local=false --set postgresql.postgresqlUrl=jdbc:postgresql://db/yontrack

echo "Bundled Postgres & RabbitMQ"

POSTGRES='select(.kind == "StatefulSet" and .metadata.name == "ontrack-postgresql")'
POSTGRES_CONTAINER="$POSTGRES | .spec.template.spec.containers[] | select(.name == \"postgresql\")"
POSTGRES_CONFIG='select(.kind == "ConfigMap" and .metadata.name == "ontrack-postgresql-configuration")'
KEYCLOAK_POSTGRES='select(.kind == "StatefulSet" and .metadata.name == "ontrack-yontrack-chart-keycloak-postgres")'
KEYCLOAK_POSTGRES_CONTAINER="$KEYCLOAK_POSTGRES | .spec.template.spec.containers[] | select(.name == \"postgresql\")"
RABBITMQ='select(.kind == "StatefulSet" and .metadata.name == "ontrack-rabbitmq")'
RABBITMQ_CONTAINER="$RABBITMQ | .spec.template.spec.containers[] | select(.name == \"rabbitmq\")"
# Runs a yq expression on each rendered manifest, without document separators
per_manifest() {
    yq e -N "$1" "$TMP/out.yaml"
}
# Resources whose name matches a regex, as Kind/name lines
resources_matching() {
    per_manifest "select(.metadata.name | test(\"$1\")) | .kind + \"/\" + .metadata.name"
}
# Environment variable of a container, as NAME=value or NAME=secret:key
env_of() {
    manifests "$1 | .env[] | select(.name == \"$2\") | .name + \"=\" + (.value // (.valueFrom.secretKeyRef.name + \":\" + .valueFrom.secretKeyRef.key))"
}
# Compact JSON with sorted keys
sorted_json() {
    manifests_json "$1" | jq -cS .
}

test_case "No Bitnami image nor chart in the default render (#183)"
if render_ok; then
    grep -qi bitnami "$TMP/out.yaml" && fail "bitnami found in: $(grep -i bitnami "$TMP/out.yaml" | head -3)"
    # The official images, on the major (and, for Postgres, the OS) of the Bitnami ones: their data is reused.
    # Minors and patches are left free, for the image updates of Dependabot
    assert_matches "Postgres image" "$(manifests "$POSTGRES_CONTAINER | .image")" 'postgres:17\.[0-9]+-bookworm'
    assert_matches "Keycloak Postgres image" "$(manifests "$KEYCLOAK_POSTGRES_CONTAINER | .image")" 'postgres:17\.[0-9]+-bookworm'
    assert_matches "RabbitMQ image" "$(manifests "$RABBITMQ_CONTAINER | .image")" 'rabbitmq:4\.[0-9]+\.[0-9]+'
fi

# Immutable fields of the StatefulSets, as rendered by the Bitnami sub-charts of 6.0.0-beta.5: helm upgrade patches them
test_case "The bundled Postgres keeps the Kubernetes identity of the Bitnami sub-chart (#183)"
if render_ok; then
    assert_equals "selector" "$(sorted_json "$POSTGRES | .spec.selector")" \
        '{"matchLabels":{"app.kubernetes.io/component":"primary","app.kubernetes.io/instance":"ontrack","app.kubernetes.io/name":"postgresql"}}'
    assert_equals "serviceName" "$(manifests "$POSTGRES | .spec.serviceName")" "ontrack-postgresql-hl"
    assert_equals "podManagementPolicy" "$(manifests "$POSTGRES | .spec.podManagementPolicy // \"OrderedReady\"")" "OrderedReady"
    assert_equals "volumeClaimTemplates" "$(sorted_json "$POSTGRES | .spec.volumeClaimTemplates")" \
        '[{"apiVersion":"v1","kind":"PersistentVolumeClaim","metadata":{"name":"data"},"spec":{"accessModes":["ReadWriteOnce"],"resources":{"requests":{"storage":"8Gi"}}}}]'
    assert_equals "services" "$(per_manifest 'select(.kind == "Service" and (.metadata.name | test("postgresql"))) | .metadata.name + " " + (.spec.clusterIP // "-") + " " + ((.spec.publishNotReadyAddresses // false) | tostring) + " " + ([.spec.ports[] | .name + ":" + (.port | tostring)] | join(","))' | sort | tr '\n' ';')" \
        "ontrack-postgresql - false tcp-postgresql:5432;ontrack-postgresql-hl None true tcp-postgresql:5432;"
    assert_equals "service selector" "$(sorted_json 'select(.kind == "Service" and .metadata.name == "ontrack-postgresql") | .spec.selector')" \
        '{"app.kubernetes.io/component":"primary","app.kubernetes.io/instance":"ontrack","app.kubernetes.io/name":"postgresql"}'
fi

test_case "The bundled RabbitMQ keeps the Kubernetes identity of the Bitnami sub-chart (#183)"
if render_ok; then
    assert_equals "selector" "$(sorted_json "$RABBITMQ | .spec.selector")" \
        '{"matchLabels":{"app.kubernetes.io/instance":"ontrack","app.kubernetes.io/name":"rabbitmq"}}'
    assert_equals "serviceName" "$(manifests "$RABBITMQ | .spec.serviceName")" "ontrack-rabbitmq-headless"
    assert_equals "podManagementPolicy" "$(manifests "$RABBITMQ | .spec.podManagementPolicy")" "OrderedReady"
    assert_equals "volumeClaimTemplates" "$(sorted_json "$RABBITMQ | .spec.volumeClaimTemplates")" \
        '[{"apiVersion":"v1","kind":"PersistentVolumeClaim","metadata":{"labels":{"app.kubernetes.io/instance":"ontrack","app.kubernetes.io/name":"rabbitmq"},"name":"data"},"spec":{"accessModes":["ReadWriteOnce"],"resources":{"requests":{"storage":"8Gi"}}}}]'
    assert_equals "services" "$(per_manifest 'select(.kind == "Service" and (.metadata.name | test("rabbitmq"))) | .metadata.name + " " + (.spec.clusterIP // "-") + " " + ([.spec.ports[] | .name + ":" + (.port | tostring)] | join(","))' | sort | tr '\n' ';')" \
        "ontrack-rabbitmq - amqp:5672;ontrack-rabbitmq-headless None amqp:5672;"
fi

test_case "The persistence of the bundled Postgres & RabbitMQ is configurable (#183)"
if render_ok --set postgresql.persistence.size=20Gi --set postgresql.persistence.storageClass=fast \
    --set rabbitmq.persistence.size=2Gi --set rabbitmq.persistence.storageClass=- --set rabbitmq.persistence.annotations.team=yontrack; then
    assert_equals "Postgres claim" "$(sorted_json "$POSTGRES | .spec.volumeClaimTemplates[0].spec")" \
        '{"accessModes":["ReadWriteOnce"],"resources":{"requests":{"storage":"20Gi"}},"storageClassName":"fast"}'
    assert_equals "RabbitMQ claim" "$(sorted_json "$RABBITMQ | .spec.volumeClaimTemplates[0] | [.metadata.annotations, .spec]")" \
        '[{"team":"yontrack"},{"accessModes":["ReadWriteOnce"],"resources":{"requests":{"storage":"2Gi"}},"storageClassName":""}]'
fi

test_case "The bundled Postgres runs on its own configuration, with max_connections (#167, #183)"
if render_ok; then
    CONFIG=$(manifests "$POSTGRES_CONFIG | .data[\"postgresql.conf\"]")
    grep -qx "max_connections = 150" <<< "$CONFIG" || fail "no max_connections = 150 in: $CONFIG"
    grep -qx "listen_addresses = '\*'" <<< "$CONFIG" || fail "no listen_addresses in: $CONFIG"
    grep -q "scram-sha-256" <<< "$(manifests "$POSTGRES_CONFIG | .data[\"pg_hba.conf\"]")" || fail "pg_hba.conf does not accept scram-sha-256"
    assert_equals "args" "$(manifests "$POSTGRES_CONTAINER | .args | join(\" \")")" \
        "postgres -c config_file=/etc/postgresql/postgresql.conf -c hba_file=/etc/postgresql/pg_hba.conf -c ident_file=/etc/postgresql/pg_ident.conf"
    assert_equals "mounted" "$(manifests "$POSTGRES | .spec.template.spec.volumes[] | select(.configMap.name == \"ontrack-postgresql-configuration\") | .name")" "config"
    CHECKSUM=$(manifests "$POSTGRES | .spec.template.metadata.annotations[\"checksum/config\"]")
    [ "$CHECKSUM" != "null" ] && [ -n "$CHECKSUM" ] || fail "no checksum/config annotation"
fi

test_case "Extra lines of the Postgres configuration are appended, and restart Postgres (#183)"
if render_ok --set postgresql.config="work_mem = 8MB"; then
    assert_equals "last line" "$(manifests "$POSTGRES_CONFIG | .data[\"postgresql.conf\"]" | sed '/^$/d' | tail -1)" "work_mem = 8MB"
    [ "$(manifests "$POSTGRES | .spec.template.metadata.annotations[\"checksum/config\"]")" != "$CHECKSUM" ] \
        || fail "the checksum does not change with the configuration"
fi

test_case "The bundled Postgres reuses the data of the Bitnami sub-chart, as a non-root user (#183)"
if render_ok; then
    MOUNT=$(manifests "$POSTGRES_CONTAINER | .volumeMounts[] | select(.name == \"data\") | .mountPath + \" \" + (.subPath // \"-\")")
    assert_equals "data mount" "$MOUNT" "/var/lib/postgresql/storage -"
    assert_equals "PGDATA" "$(env_of "$POSTGRES_CONTAINER" PGDATA)" "PGDATA=/var/lib/postgresql/storage/data"
    assert_equals "pod security" "$(sorted_json "$POSTGRES | .spec.template.spec.securityContext")" \
        '{"fsGroup":1001,"fsGroupChangePolicy":"OnRootMismatch","runAsGroup":1001,"runAsNonRoot":true,"runAsUser":1001,"seccompProfile":{"type":"RuntimeDefault"}}'
    assert_equals "container security" "$(sorted_json "$POSTGRES_CONTAINER | .securityContext")" \
        '{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true}'
    assert_equals "credentials" "$(env_of "$POSTGRES_CONTAINER" POSTGRES_USER) $(env_of "$POSTGRES_CONTAINER" POSTGRES_PASSWORD) $(env_of "$POSTGRES_CONTAINER" POSTGRES_DB)" \
        "POSTGRES_USER=ontrack-postgresql:username POSTGRES_PASSWORD=ontrack-postgresql:password POSTGRES_DB=ontrack"
    assert_equals "secret" "$(manifests 'select(.kind == "Secret" and .metadata.name == "ontrack-postgresql") | .data.username + " " + .data.password')" \
        "$(printf ontrack | base64) $(printf ontrack | base64)"
fi

test_case "The backend and the contract migrations Job read the credentials of the bundled Postgres from its secret (#183)"
if render_ok "${ZDU[@]}" --set postgresql.auth.username=yt --set postgresql.auth.password=s3cret; then
    for container in "$ONTRACK_CONTAINER" "$CONTRACT_CONTAINER"; do
        assert_equals "username" "$(env_of "$container" SPRING_DATASOURCE_USERNAME)" "SPRING_DATASOURCE_USERNAME=ontrack-postgresql:username"
        assert_equals "password" "$(env_of "$container" SPRING_DATASOURCE_PASSWORD)" "SPRING_DATASOURCE_PASSWORD=ontrack-postgresql:password"
    done
    assert_equals "secret" "$(manifests 'select(.kind == "Secret" and .metadata.name == "ontrack-postgresql") | .data.username + " " + .data.password')" \
        "$(printf yt | base64) $(printf s3cret | base64)"
fi

test_case "External Postgres: no Postgres resource (#136, #183)"
if render_ok --set postgresql.local=false --set postgresql.postgresqlUrl=jdbc:postgresql://db/yontrack; then
    assert_equals "Postgres resources" "$(resources_matching "^ontrack-postgresql")" ""
    assert_equals "username" "$(env_of "$ONTRACK_CONTAINER" SPRING_DATASOURCE_USERNAME)" "SPRING_DATASOURCE_USERNAME=ontrack"
    assert_equals "RabbitMQ" "$(manifests "$RABBITMQ | .metadata.name")" "ontrack-rabbitmq"
fi

test_case "The Keycloak Postgres keeps its identity, and its data in a new folder of its volume (#183)"
if render_ok; then
    assert_equals "serviceName" "$(manifests "$KEYCLOAK_POSTGRES | .spec.serviceName")" "keycloak-postgres"
    assert_equals "selector" "$(sorted_json "$KEYCLOAK_POSTGRES | .spec.selector")" \
        '{"matchLabels":{"app.kubernetes.io/instance":"ontrack","app.kubernetes.io/name":"yontrack-chart-keycloak-postgres"}}'
    assert_equals "volumeClaimTemplates" "$(manifests "$KEYCLOAK_POSTGRES | .spec.volumeClaimTemplates")" "null"
    VOLUME=$(manifests "$KEYCLOAK_POSTGRES_CONTAINER | .volumeMounts[] | select(.mountPath == \"/var/lib/postgresql/storage\") | .name")
    assert_equals "claim" "$(manifests "$KEYCLOAK_POSTGRES | .spec.template.spec.volumes[] | select(.name == \"$VOLUME\") | .persistentVolumeClaim.claimName")" \
        "ontrack-yontrack-chart-keycloak-postgres-pvc"
    assert_equals "subPath" "$(manifests "$KEYCLOAK_POSTGRES_CONTAINER | .volumeMounts[] | select(.name == \"$VOLUME\") | .subPath")" "postgresql"
    assert_equals "PGDATA" "$(env_of "$KEYCLOAK_POSTGRES_CONTAINER" PGDATA)" "PGDATA=/var/lib/postgresql/storage/data"
    assert_equals "credentials" "$(env_of "$KEYCLOAK_POSTGRES_CONTAINER" POSTGRES_USER) $(env_of "$KEYCLOAK_POSTGRES_CONTAINER" POSTGRES_DB)" \
        "POSTGRES_USER=keycloak POSTGRES_DB=keycloak"
    grep -qx "listen_addresses = '\*'" <<< "$(manifests 'select(.kind == "ConfigMap" and .metadata.name == "ontrack-yontrack-chart-keycloak-postgres-configuration") | .data["postgresql.conf"]')" \
        || fail "no configuration for the Keycloak Postgres"
    PORT=$(manifests 'select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart-keycloak-postgres") | .spec.ports[0].targetPort')
    assert_equals "Service port" "$(manifests "$KEYCLOAK_POSTGRES_CONTAINER | .ports[] | select(.name == \"$PORT\") | .containerPort")" "5432"
fi

test_case "The Keycloak Postgres reads its credentials from a secret when configured (#183)"
if render_ok --set auth.keycloak.persistence.connection.secret.enabled=true; then
    assert_equals "credentials" "$(env_of "$KEYCLOAK_POSTGRES_CONTAINER" POSTGRES_USER) $(env_of "$KEYCLOAK_POSTGRES_CONTAINER" POSTGRES_PASSWORD)" \
        "POSTGRES_USER=keycloak-postgresql:username POSTGRES_PASSWORD=keycloak-postgresql:password"
fi

test_case "The bundled RabbitMQ: AMQP only, on a new data folder (#183)"
if render_ok; then
    assert_equals "15672" "$(per_manifest '.. | select(tag == "!!int" and . == 15672)')" ""
    assert_equals "ports" "$(manifests "$RABBITMQ_CONTAINER | [.ports[] | .name + \":\" + (.containerPort | tostring)] | join(\",\")")" "amqp:5672"
    assert_equals "data mount" "$(manifests "$RABBITMQ_CONTAINER | .volumeMounts[] | select(.name == \"data\") | .mountPath + \" \" + .subPath")" \
        "/var/lib/rabbitmq rabbitmq"
    CONF=$(manifests 'select(.kind == "Secret" and .metadata.name == "ontrack-rabbitmq") | .data["rabbitmq.conf"]' | base64 -d)
    grep -qx "default_user = ontrack" <<< "$CONF" || fail "no default_user in: $CONF"
    grep -qx "default_pass = ontrack" <<< "$CONF" || fail "no default_pass in: $CONF"
    grep -qx "loopback_users = none" <<< "$CONF" || fail "no loopback_users in: $CONF"
    [ "$(manifests "$RABBITMQ | .spec.template.metadata.annotations[\"checksum/secret\"]")" != "null" ] || fail "no checksum/secret annotation"
    assert_equals "readiness" "$(manifests_json "$RABBITMQ_CONTAINER | .readinessProbe.tcpSocket")" '{"port":"amqp"}'
    assert_equals "liveness" "$(manifests "$RABBITMQ_CONTAINER | .livenessProbe.exec.command | join(\" \")")" "rabbitmq-diagnostics -q ping"
    assert_equals "backend host" "$(env_of "$ONTRACK_CONTAINER" SPRING_RABBITMQ_HOST)" "SPRING_RABBITMQ_HOST=ontrack-rabbitmq"
    assert_equals "backend credentials" "$(env_of "$ONTRACK_CONTAINER" SPRING_RABBITMQ_USERNAME) $(env_of "$ONTRACK_CONTAINER" SPRING_RABBITMQ_PASSWORD)" \
        "SPRING_RABBITMQ_USERNAME=ontrack-rabbitmq:username SPRING_RABBITMQ_PASSWORD=ontrack-rabbitmq:password"
fi

test_case "External RabbitMQ: no RabbitMQ resource, the backend uses rabbitmq.external (#183)"
if render_ok --set rabbitmq.local=false --set rabbitmq.external.host=mq.example.com --set rabbitmq.external.ssl=true \
    --set rabbitmq.auth.username=yt --set rabbitmq.auth.password=s3cret; then
    assert_equals "RabbitMQ resources" "$(resources_matching "rabbitmq")" ""
    assert_equals "env" "$(manifests "$ONTRACK_CONTAINER | .env[] | select(.name | test(\"^SPRING_RABBITMQ\")) | .name + \"=\" + .value" | tr '\n' ' ')" \
        "SPRING_RABBITMQ_HOST=mq.example.com SPRING_RABBITMQ_PORT=5672 SPRING_RABBITMQ_VIRTUAL_HOST=/ SPRING_RABBITMQ_SSL_ENABLED=true SPRING_RABBITMQ_USERNAME=yt SPRING_RABBITMQ_PASSWORD=s3cret "
fi

test_case "External RabbitMQ requires a host (#183)"
render_fails_with "rabbitmq.external.host is required when rabbitmq.local is false" --set rabbitmq.local=false

# RabbitMQ credentials of a container, one definition per word: a duplicated variable shows up twice
rabbitmq_credentials() {
    echo "$(env_of "$1" SPRING_RABBITMQ_USERNAME | tr '\n' ' ')$(env_of "$1" SPRING_RABBITMQ_PASSWORD | tr '\n' ' ')"
}
RABBITMQ_CREDENTIALS_ENV='[{"name":"SPRING_RABBITMQ_USERNAME","valueFrom":{"secretKeyRef":{"name":"my-broker-default-user","key":"username"}}},{"name":"SPRING_RABBITMQ_PASSWORD","valueFrom":{"secretKeyRef":{"name":"my-broker-default-user","key":"password"}}}]'

test_case "External RabbitMQ: the credentials set in ontrack.env are not duplicated, in the backend and the Job (#215)"
if render_ok "${ZDU[@]}" --set rabbitmq.local=false --set rabbitmq.external.host=mq.example.com \
    --set-json "ontrack.env=$RABBITMQ_CREDENTIALS_ENV"; then
    for container in "$ONTRACK_CONTAINER" "$CONTRACT_CONTAINER"; do
        assert_equals "credentials" "$(rabbitmq_credentials "$container")" \
            "SPRING_RABBITMQ_USERNAME=my-broker-default-user:username SPRING_RABBITMQ_PASSWORD=my-broker-default-user:password "
    done
fi

test_case "External RabbitMQ: the credentials set in ontrack.envMap are not duplicated, in the backend and the Job (#215)"
if render_ok "${ZDU[@]}" --set rabbitmq.local=false --set rabbitmq.external.host=mq.example.com \
    --set ontrack.envMap.SPRING_RABBITMQ_USERNAME=yt --set ontrack.envMap.SPRING_RABBITMQ_PASSWORD=s3cret; then
    for container in "$ONTRACK_CONTAINER" "$CONTRACT_CONTAINER"; do
        assert_equals "credentials" "$(rabbitmq_credentials "$container")" \
            "SPRING_RABBITMQ_USERNAME=yt SPRING_RABBITMQ_PASSWORD=s3cret "
    done
fi

test_case "Bundled RabbitMQ: the credentials set in ontrack.env are not duplicated (#215)"
if render_ok --set-json "ontrack.env=$RABBITMQ_CREDENTIALS_ENV"; then
    assert_equals "credentials" "$(rabbitmq_credentials "$ONTRACK_CONTAINER")" \
        "SPRING_RABBITMQ_USERNAME=my-broker-default-user:username SPRING_RABBITMQ_PASSWORD=my-broker-default-user:password "
fi

test_case "Values of the Bitnami sub-charts fail the render (#183)"
# <value set> <key named by the error>
while read -r stale key; do
    render_fails_with "$key is not supported since 6.0" --set "$stale"
    render_fails_with "\"Upgrading to 6.x\"" --set "$stale"
done <<'CASES'
postgresql.primary.nodeSelector.pool=db postgresql.primary
postgresql.persistence.existingClaim=pvc postgresql.persistence.existingClaim
rabbitmq.image.registry=docker.io rabbitmq.image.registry
rabbitmq.auth.erlangCookie=x rabbitmq.auth.erlangCookie
rabbitmq.clustering.enabled=false rabbitmq.clustering
rabbitmq.replicaCount=1 rabbitmq.replicaCount
CASES

test_case "Node placement & resources of the bundled Postgres & RabbitMQ (#183)"
if render_ok --set postgresql.nodeSelector.pool=db --set 'rabbitmq.tolerations[0].key=mq' \
    --set postgresql.resources.limits.memory=1Gi; then
    assert_equals "Postgres node selector" "$(manifests_json "$POSTGRES | .spec.template.spec.nodeSelector")" '{"pool":"db"}'
    assert_equals "RabbitMQ tolerations" "$(manifests_json "$RABBITMQ | .spec.template.spec.tolerations")" '[{"key":"mq"}]'
    assert_equals "Postgres resources" "$(sorted_json "$POSTGRES_CONTAINER | .resources")" \
        '{"limits":{"cpu":"150m","memory":"1Gi"},"requests":{"cpu":"100m","memory":"128Mi"}}'
    assert_equals "RabbitMQ resources" "$(sorted_json "$RABBITMQ_CONTAINER | .resources")" \
        '{"limits":{"cpu":"375m","memory":"384Mi"},"requests":{"cpu":"250m","memory":"256Mi"}}'
fi

test_case "No NetworkPolicy by default (#183)"
if render_ok; then
    assert_equals "policies" "$(manifests 'select(.kind == "NetworkPolicy") | .metadata.name')" ""
fi

test_case "NetworkPolicies of the bundled Postgres & RabbitMQ (#183)"
if render_ok --set networkPolicy.enabled=true --set 'networkPolicy.from[0].namespaceSelector.matchLabels.team=ops'; then
    assert_equals "policies" "$(per_manifest 'select(.kind == "NetworkPolicy") | .metadata.name' | sort | tr '\n' ' ')" "ontrack-postgresql ontrack-rabbitmq "
    assert_equals "Postgres" "$(sorted_json 'select(.kind == "NetworkPolicy" and .metadata.name == "ontrack-postgresql") | .spec')" \
        '{"ingress":[{"from":[{"podSelector":{}},{"namespaceSelector":{"matchLabels":{"team":"ops"}}}],"ports":[{"port":5432,"protocol":"TCP"}]}],"podSelector":{"matchLabels":{"app.kubernetes.io/component":"primary","app.kubernetes.io/instance":"ontrack","app.kubernetes.io/name":"postgresql"}},"policyTypes":["Ingress"]}'
    assert_equals "RabbitMQ ports" "$(manifests_json 'select(.kind == "NetworkPolicy" and .metadata.name == "ontrack-rabbitmq") | .spec.ingress[0].ports')" \
        '[{"port":5672,"protocol":"TCP"}]'
fi

test_case "NetworkPolicies: none for external services (#183)"
if render_ok --set networkPolicy.enabled=true --set rabbitmq.local=false --set rabbitmq.external.host=mq \
    --set postgresql.local=false --set postgresql.postgresqlUrl=jdbc:postgresql://db/yontrack; then
    assert_equals "policies" "$(manifests 'select(.kind == "NetworkPolicy") | .metadata.name')" ""
fi

test_case "OpenShift: no security context on the bundled Postgres & RabbitMQ (#183)"
if render_ok --set openshift.enabled=true; then
    for workload in "$POSTGRES" "$KEYCLOAK_POSTGRES" "$RABBITMQ"; do
        assert_equals "runAsUser/fsGroup" "$(manifests "$workload | .. | select(has(\"runAsUser\") or has(\"fsGroup\")) | path | join(\".\")" 2> /dev/null)" ""
        assert_equals "security contexts" "$(manifests "$workload | [.spec.template.spec.securityContext, .spec.template.spec.containers[].securityContext] | map(select(. != null)) | length")" "0"
    done
fi

echo "High availability"

# Two backends: two values, the defaults of the bundled Postgres have room for them
HA=("${ZDU[@]}" --set ontrack.replicas=2)
ONTRACK_PDB='select(.kind == "PodDisruptionBudget" and .metadata.name == "ontrack-yontrack-chart")'
UI_PDB='select(.kind == "PodDisruptionBudget" and .metadata.name == "ontrack-yontrack-chart-ui")'
# Counting only the pods of the same ReplicaSet, on the nodes they tolerate (#179)
SOFT_SPREAD='[{"maxSkew":1,"topologyKey":"kubernetes.io/hostname","whenUnsatisfiable":"ScheduleAnyway","labelSelector":{"matchLabels":{"app.kubernetes.io/name":"yontrack-chart","app.kubernetes.io/instance":"ontrack"}},"matchLabelKeys":["pod-template-hash"],"nodeTaintsPolicy":"Honor"}]'
SOFT_UI_SPREAD='[{"maxSkew":1,"topologyKey":"kubernetes.io/hostname","whenUnsatisfiable":"ScheduleAnyway","labelSelector":{"matchLabels":{"app.kubernetes.io/name":"yontrack-chart-ui","app.kubernetes.io/instance":"ontrack"}},"matchLabelKeys":["pod-template-hash"],"nodeTaintsPolicy":"Honor"}]'

test_case "By default, one backend and one UI, without disruption budgets nor spread (#168)"
if render_ok; then
    assert_equals "backend replicas" "$(manifests "$ONTRACK | .spec.replicas")" "1"
    assert_equals "PDBs" "$(manifests 'select(.kind == "PodDisruptionBudget" and (.metadata.name | test("^ontrack-yontrack-chart"))) | .metadata.name')" ""
    assert_equals "backend spread" "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints")" "null"
    assert_equals "UI spread" "$(manifests_json "$UI | .spec.template.spec.topologySpreadConstraints")" "null"
fi

test_case "One backend with zero-downtime upgrades: no backend disruption budget nor spread (#168, #179)"
if render_ok "${ZDU[@]}" --set ontrack.replicas=1; then
    assert_equals "backend replicas" "$(manifests "$ONTRACK | .spec.replicas")" "1"
    assert_equals "backend PDB" "$(manifests "$ONTRACK_PDB | .metadata.name")" ""
    assert_equals "backend spread" "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints")" "null"
fi

test_case "Two backends with zero-downtime upgrades: a disruption budget and a spread across nodes (#168)"
if render_ok "${HA[@]}"; then
    assert_equals "backend replicas" "$(manifests "$ONTRACK | .spec.replicas")" "2"
    assert_equals "strategy" "$(manifests_json "$ONTRACK | .spec.strategy")" "$ROLLING"
    assert_equals "PDB max unavailable" "$(manifests "$ONTRACK_PDB | .spec.maxUnavailable")" "1"
    assert_equals "PDB selector" "$(manifests_json "$ONTRACK_PDB | .spec.selector")" "$(manifests_json "$ONTRACK | .spec.selector")"
    assert_equals "backend spread" "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints")" "$SOFT_SPREAD"
    assert_equals "UI PDB" "$(manifests "$UI_PDB | .metadata.name")" ""
fi

test_case "Several backends need zero-downtime upgrades (#168)"
render_fails_with "ontrack.replicas above 1 requires ontrack.zeroDowntimeUpgrades: true" --set ontrack.replicas=2

test_case "Several backends need a key store outside the data volume (#168)"
render_fails_with "ontrack.zeroDowntimeUpgrades requires ontrack.config.key_store to be jdbc or secret" \
    "${HA[@]}" --set ontrack.config.key_store=file

test_case "The spread of the backends can be hard, on another topology key (#168)"
if render_ok "${HA[@]}" --set ontrack.topologySpread.whenUnsatisfiable=DoNotSchedule \
    --set ontrack.topologySpread.topologyKey=topology.kubernetes.io/zone; then
    assert_equals "spread" "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints[0] | [.topologyKey, .whenUnsatisfiable]")" \
        '["topology.kubernetes.io/zone","DoNotSchedule"]'
    assert_equals "per ReplicaSet, on tolerated nodes (#179)" \
        "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints[0] | [.matchLabelKeys, .nodeTaintsPolicy]")" \
        '[["pod-template-hash"],"Honor"]'
fi

test_case "A hard spread of the backends keeps two domains (#181)"
if render_ok "${HA[@]}" --set ontrack.topologySpread.whenUnsatisfiable=DoNotSchedule; then
    assert_equals "min domains" "$(manifests "$ONTRACK | .spec.template.spec.topologySpreadConstraints[0].minDomains")" "2"
fi
if render_ok "${HA[@]}" --set ontrack.topologySpread.whenUnsatisfiable=DoNotSchedule --set ontrack.topologySpread.minDomains=3; then
    assert_equals "min domains" "$(manifests "$ONTRACK | .spec.template.spec.topologySpreadConstraints[0].minDomains")" "3"
fi
if render_ok "${HA[@]}" --set ontrack.topologySpread.whenUnsatisfiable=DoNotSchedule --set ontrack.topologySpread.minDomains=0; then
    assert_equals "no min domains" "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints[0] | has(\"minDomains\")")" "false"
fi

test_case "A soft spread of the backends has no min domains, which the API rejects with ScheduleAnyway (#181)"
if render_ok "${HA[@]}" --set ontrack.topologySpread.minDomains=3; then
    assert_equals "no min domains" "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints[0] | has(\"minDomains\")")" "false"
fi

test_case "The spread of the backends can be disabled (#168)"
if render_ok "${HA[@]}" --set ontrack.topologySpread.enabled=false; then
    assert_equals "spread" "$(manifests_json "$ONTRACK | .spec.template.spec.topologySpreadConstraints")" "null"
fi

test_case "Two UIs: a disruption budget and a spread across nodes (#168)"
if render_ok --set ontrack.ui.replicas=2; then
    assert_equals "UI PDB max unavailable" "$(manifests "$UI_PDB | .spec.maxUnavailable")" "1"
    assert_equals "UI PDB selector" "$(manifests_json "$UI_PDB | .spec.selector")" "$(manifests_json "$UI | .spec.selector")"
    assert_equals "UI spread" "$(manifests_json "$UI | .spec.template.spec.topologySpreadConstraints")" "$SOFT_UI_SPREAD"
    assert_equals "backend PDB" "$(manifests "$ONTRACK_PDB | .metadata.name")" ""
fi

test_case "The spread of the UIs can be hard, or disabled (#168)"
if render_ok --set ontrack.ui.replicas=2 --set ontrack.ui.topologySpread.whenUnsatisfiable=DoNotSchedule; then
    assert_equals "UI spread" "$(manifests "$UI | .spec.template.spec.topologySpreadConstraints[0].whenUnsatisfiable")" "DoNotSchedule"
fi
if render_ok --set ontrack.ui.replicas=2 --set ontrack.ui.topologySpread.enabled=false; then
    assert_equals "UI spread" "$(manifests_json "$UI | .spec.template.spec.topologySpreadConstraints")" "null"
fi

test_case "A hard spread of the UIs keeps two domains, a soft one has no min domains (#181)"
if render_ok --set ontrack.ui.replicas=2 --set ontrack.ui.topologySpread.whenUnsatisfiable=DoNotSchedule; then
    assert_equals "UI min domains" "$(manifests "$UI | .spec.template.spec.topologySpreadConstraints[0].minDomains")" "2"
fi
if render_ok --set ontrack.ui.replicas=2 --set ontrack.ui.topologySpread.whenUnsatisfiable=DoNotSchedule --set ontrack.ui.topologySpread.minDomains=0; then
    assert_equals "UI no min domains" "$(manifests_json "$UI | .spec.template.spec.topologySpreadConstraints[0] | has(\"minDomains\")")" "false"
fi
if render_ok --set ontrack.ui.replicas=2; then
    assert_equals "UI soft, no min domains" "$(manifests_json "$UI | .spec.template.spec.topologySpreadConstraints[0] | has(\"minDomains\")")" "false"
fi

test_case "The connection budget counts every backend, and the surge (#168)"
render_fails_with "the backends need up to 160 (4 backends × 30 + hook Job 30 + 10), above postgresql.maxConnections (150)" \
    "${ZDU[@]}" --set ontrack.replicas=3
render_ok "${ZDU[@]}" --set ontrack.replicas=3 --set postgresql.maxConnections=160

echo "UI sign-out"

# Environment variables of the UI container whose name matches a regex, as NAME=value
ui_env() {
    manifests "select(.kind == \"Deployment\" and (.metadata.name | test(\"-ui$\"))) | .spec.template.spec.containers[] | select(.name == \"yontrack-chart-ui\") | .env[] | select(.name | test(\"$1\")) | .name + \"=\" + .value"
}

# Renders the NOTES with a client-side install dry-run into $TMP/notes.txt
render_notes() {
    if ! helm install ontrack "$CHART" --dry-run=client --set ontrack.config.license.key=test-key "$@" > "$TMP/install.txt" 2> "$TMP/err.txt"; then
        fail "rendering of the notes failed: $(grep -i error "$TMP/err.txt")"
    fi
    sed -n '/^NOTES:/,$p' "$TMP/install.txt" > "$TMP/notes.txt"
    if ! [ -s "$TMP/notes.txt" ]; then
        fail "no notes rendered"
    fi
}

OIDC=(--set auth.kind=oidc --set auth.oidc.issuer=https://idp.example.com --set ontrack.url=https://yontrack.example.com)

test_case "Federated sign-out is enabled by default for OIDC"
if render_ok "${OIDC[@]}"; then
    assert_equals "Sign-out env" "$(ui_env 'SIGNOUT')" "NEXTAUTH_FEDERATED_SIGNOUT=true"
fi

test_case "Federated sign-out can be disabled for OIDC"
if render_ok "${OIDC[@]}" --set auth.oidc.federatedSignOut=false; then
    assert_equals "Sign-out env" "$(ui_env 'SIGNOUT')" "NEXTAUTH_FEDERATED_SIGNOUT=false"
fi

test_case "No federated sign-out setting for Keycloak"
if render_ok --set auth.oidc.federatedSignOut=false; then
    assert_equals "Sign-out env" "$(ui_env 'SIGNOUT')" ""
fi

test_case "The notes name the post-logout redirect URI for OIDC"
render_notes "${OIDC[@]}"
if ! grep -qF "https://yontrack.example.com/api/auth/signout-complete" "$TMP/notes.txt"; then
    fail "post-logout redirect URI not in the notes"
fi

test_case "No post-logout redirect URI in the notes when federated sign-out is disabled"
render_notes "${OIDC[@]}" --set auth.oidc.federatedSignOut=false
if grep -qF "signout-complete" "$TMP/notes.txt"; then
    fail "post-logout redirect URI in the notes"
fi

test_case "No post-logout redirect URI in the notes for Keycloak"
render_notes
if grep -qF "signout-complete" "$TMP/notes.txt"; then
    fail "post-logout redirect URI in the notes"
fi

echo "Keycloak replicas"

KEYCLOAK='select(.kind == "Deployment" and .metadata.name == "ontrack-yontrack-chart-keycloak")'
TEST_LDAP='select(.kind == "Deployment" and .metadata.name == "ontrack-yontrack-chart-ldap")'

test_case "Keycloak and the test LDAP do not follow the UI replicas (#166)"
if render_ok -f "$LDAP" --set auth.keycloak.ldap.testing.enabled=true --set ontrack.ui.replicas=3; then
    assert_equals "UI replicas" "$(manifests "$UI | .spec.replicas")" "3"
    assert_equals "Keycloak replicas" "$(manifests "$KEYCLOAK | .spec.replicas")" "1"
    assert_equals "test LDAP replicas" "$(manifests "$TEST_LDAP | .spec.replicas")" "1"
fi

test_case "Keycloak replicas are set by auth.keycloak.replicas"
if render_ok --set auth.keycloak.replicas=2; then
    assert_equals "Keycloak replicas" "$(manifests "$KEYCLOAK | .spec.replicas")" "2"
    assert_equals "UI replicas" "$(manifests "$UI | .spec.replicas")" "1"
fi

echo "Keycloak theme"

test_case "The theme archive does not depend on the checkout time, umask or owner (#99)"
for run in 1 2; do
    mkdir -p "$TMP/themes$run"
    cp -R "$CHART/files/themes/yontrack" "$TMP/themes$run/"
done
# Second checkout: later timestamps, other permissions
find "$TMP/themes2" -exec touch -t 203001010000 {} +
chmod -R g+w "$TMP/themes2"
for run in 1 2; do
    if ! THEMES="$TMP/themes$run" ./scripts/build-theme.sh "$TMP/theme$run.tar.gz"; then
        fail "theme archive build failed"
    fi
done
if ! cmp -s "$TMP/theme1.tar.gz" "$TMP/theme2.tar.gz"; then
    fail "the theme archive changes between two checkouts of the same files"
fi

echo "Kubernetes post-processing of auto-versioning (#203)"

AV_K8S=(--set autoVersioning.kubernetes.enabled=true)
AV_ROLE='select(.kind == "Role" and .metadata.name == "ontrack-yontrack-chart-av-kubernetes")'
AV_BINDING='select(.kind == "RoleBinding" and .metadata.name == "ontrack-yontrack-chart-av-kubernetes")'
AV_NETPOL='select(.kind == "NetworkPolicy" and .metadata.name == "ontrack-yontrack-chart-av-kubernetes")'
# Values rendering, between them, every pod of the chart (Keycloak users and the LDAP exclude each other)
ALL_PODS=(-f "$USERS" --set auditTrail.minio.enabled=true --set ontrack.zeroDowntimeUpgrades=true)
LDAP_PODS=(-f "$LDAP" --set auth.keycloak.ldap.testing.enabled=true)
# Every pod template, as "<kind>/<name> <automountServiceAccountToken>"
pod_tokens() {
    # yq e (one document at a time): with ea, the string concatenation would combine all the documents
    yq e 'select(.spec.template.spec) | .kind + "/" + .metadata.name + " " + (.spec.template.spec.automountServiceAccountToken | tostring)' "$TMP/out.yaml" | grep -v '^---$'
}
# Kubernetes post-processing env vars of the backend, as NAME=value
av_env() {
    manifests "$ONTRACK_CONTAINER | .env[] | select(.name | test(\"^ONTRACK_EXTENSION_KUBERNETES_\")) | .name + \"=\" + .value"
}

test_case "By default, no pod mounts a service account token, and no RBAC or NetworkPolicy for the Jobs"
if render_ok "${LDAP_PODS[@]}"; then
    assert_equals "test LDAP pod" "$(pod_tokens | grep -- '-ldap ')" "Deployment/ontrack-yontrack-chart-ldap false"
    assert_equals "pods mounting a token" "$(pod_tokens | grep -v ' false$')" ""
fi
if render_ok "${ALL_PODS[@]}"; then
    assert_equals "pods" "$(pod_tokens | wc -l | tr -d ' ')" "9"
    assert_equals "pods mounting a token" "$(pod_tokens | grep -v ' false$')" ""
    assert_equals "env" "$(av_env)" "ONTRACK_EXTENSION_KUBERNETES_ENABLED=false"
    assert_equals "Role" "$(manifests "$AV_ROLE | .kind")" ""
    assert_equals "RoleBinding" "$(manifests "$AV_BINDING | .kind")" ""
    assert_equals "NetworkPolicy" "$(manifests "$AV_NETPOL | .kind")" ""
fi

test_case "Enabled, only the backend mounts the token of its service account"
if render_ok "${ALL_PODS[@]}" "${AV_K8S[@]}"; then
    assert_equals "pods mounting a token" "$(pod_tokens | grep -v ' false$')" "Deployment/ontrack-yontrack-chart true"
fi
if render_ok "${LDAP_PODS[@]}" "${AV_K8S[@]}"; then
    assert_equals "pods mounting a token" "$(pod_tokens | grep -v ' false$')" "Deployment/ontrack-yontrack-chart true"
fi

test_case "Enabled, a Role with exactly the permissions of the post-processing, bound in the release namespace"
if render_ok "${AV_K8S[@]}"; then
    assert_equals "Role namespace" "$(manifests "$AV_ROLE | .metadata.namespace")" "default"
    assert_json "$(manifests_json "$AV_ROLE | .rules")" '[.[] | {apiGroups, resources, verbs}]' \
        '[{"apiGroups":["batch"],"resources":["jobs"],"verbs":["create","get","list","delete"]},{"apiGroups":[""],"resources":["pods"],"verbs":["get","list"]},{"apiGroups":[""],"resources":["pods/log"],"verbs":["get"]},{"apiGroups":[""],"resources":["secrets"],"verbs":["create","delete"]}]'
    assert_equals "RoleBinding namespace" "$(manifests "$AV_BINDING | .metadata.namespace")" "default"
    assert_json "$(manifests_json "$AV_BINDING")" '[.roleRef.name, .subjects]' \
        '["ontrack-yontrack-chart-av-kubernetes",[{"kind":"ServiceAccount","name":"ontrack-yontrack-chart","namespace":"default"}]]'
    assert_equals "env" "$(av_env)" "ONTRACK_EXTENSION_KUBERNETES_ENABLED=true"
    assert_equals "NetworkPolicy" "$(manifests "$AV_NETPOL | .kind")" ""
fi

test_case "Enabled with a namespace, the Role and its binding are in it, for the service account of the release namespace"
if render_ok "${AV_K8S[@]}" --set autoVersioning.kubernetes.namespace=yontrack-av --set serviceAccount.name=yontrack; then
    assert_equals "Role namespace" "$(manifests "$AV_ROLE | .metadata.namespace")" "yontrack-av"
    assert_equals "RoleBinding namespace" "$(manifests "$AV_BINDING | .metadata.namespace")" "yontrack-av"
    assert_json "$(manifests_json "$AV_BINDING")" '.subjects' '[{"kind":"ServiceAccount","name":"yontrack","namespace":"default"}]'
    assert_equals "namespace env" "$(av_env | grep NAMESPACE)" "ONTRACK_EXTENSION_KUBERNETES_NAMESPACE=yontrack-av"
fi

test_case "Enabled without RBAC creation, no Role or RoleBinding"
if render_ok "${AV_K8S[@]}" --set autoVersioning.kubernetes.rbac.create=false; then
    assert_equals "Role" "$(manifests "$AV_ROLE | .kind")" ""
    assert_equals "RoleBinding" "$(manifests "$AV_BINDING | .kind")" ""
fi

test_case "Every property of the post-processing has its env var; lists are comma-joined"
cat > "$TMP/av-k8s.yaml" <<'EOF'
autoVersioning:
  kubernetes:
    enabled: true
    namespace: yontrack-av
    harness:
      image: alpine/git:v2.50.0
    git:
      userName: Bot
      userEmail: bot@example.com
    allowed:
      images: ["busybox:*", "node:22"]
      secrets: [npm-token, gh-token]
    job:
      timeout: 5m
      maxTimeout: 20m
      ttl: 2h
      pollInterval: 10s
      logTailLines: 200
      imagePullSecrets: [registry]
      runAsUser: 2000
      runAsGroup: 3000
      fsGroup: 4000
      resources:
        requests:
          cpu: 200m
          memory: 512Mi
        limits:
          cpu: ""
          memory: 2Gi
EOF
if render_ok -f "$TMP/av-k8s.yaml"; then
    assert_equals "env" "$(av_env | sort | tr '\n' ' ')" "$(printf '%s ' \
        ONTRACK_EXTENSION_KUBERNETES_ALLOWED_IMAGES=busybox:*,node:22 \
        ONTRACK_EXTENSION_KUBERNETES_ALLOWED_SECRETS=npm-token,gh-token \
        ONTRACK_EXTENSION_KUBERNETES_ENABLED=true \
        ONTRACK_EXTENSION_KUBERNETES_GIT_USEREMAIL=bot@example.com \
        ONTRACK_EXTENSION_KUBERNETES_GIT_USERNAME=Bot \
        ONTRACK_EXTENSION_KUBERNETES_HARNESS_IMAGE=alpine/git:v2.50.0 \
        ONTRACK_EXTENSION_KUBERNETES_JOB_FSGROUP=4000 \
        ONTRACK_EXTENSION_KUBERNETES_JOB_IMAGEPULLSECRETS=registry \
        ONTRACK_EXTENSION_KUBERNETES_JOB_LOGTAILLINES=200 \
        ONTRACK_EXTENSION_KUBERNETES_JOB_MAXTIMEOUT=20m \
        ONTRACK_EXTENSION_KUBERNETES_JOB_POLLINTERVAL=10s \
        ONTRACK_EXTENSION_KUBERNETES_JOB_RESOURCES_LIMITS_CPU= \
        ONTRACK_EXTENSION_KUBERNETES_JOB_RESOURCES_LIMITS_MEMORY=2Gi \
        ONTRACK_EXTENSION_KUBERNETES_JOB_RESOURCES_REQUESTS_CPU=200m \
        ONTRACK_EXTENSION_KUBERNETES_JOB_RESOURCES_REQUESTS_MEMORY=512Mi \
        ONTRACK_EXTENSION_KUBERNETES_JOB_RUNASGROUP=3000 \
        ONTRACK_EXTENSION_KUBERNETES_JOB_RUNASUSER=2000 \
        ONTRACK_EXTENSION_KUBERNETES_JOB_TIMEOUT=5m \
        ONTRACK_EXTENSION_KUBERNETES_JOB_TTL=2h \
        ONTRACK_EXTENSION_KUBERNETES_NAMESPACE=yontrack-av)"
fi

test_case "The properties of the post-processing are not rendered when it is disabled"
if render_ok -f "$TMP/av-k8s.yaml" --set autoVersioning.kubernetes.enabled=false; then
    assert_equals "env" "$(av_env)" "ONTRACK_EXTENSION_KUBERNETES_ENABLED=false"
fi

test_case "The NetworkPolicy of the Jobs: no ingress, egress to DNS and TCP 443 & 22, in the Jobs namespace"
if render_ok "${AV_K8S[@]}" --set autoVersioning.kubernetes.networkPolicy.enabled=true --set autoVersioning.kubernetes.namespace=yontrack-av; then
    assert_equals "namespace" "$(manifests "$AV_NETPOL | .metadata.namespace")" "yontrack-av"
    assert_json "$(manifests_json "$AV_NETPOL | .spec")" '[.podSelector, .policyTypes, .ingress]' \
        '[{"matchLabels":{"app.kubernetes.io/managed-by":"yontrack"}},["Ingress","Egress"],null]'
    assert_json "$(manifests_json "$AV_NETPOL | .spec")" '.egress' \
        '[{"ports":[{"port":53,"protocol":"UDP"},{"port":53,"protocol":"TCP"}]},{"ports":[{"port":443,"protocol":"TCP"},{"port":22,"protocol":"TCP"}]}]'
fi

test_case "The egress rules of the NetworkPolicy of the Jobs can be replaced"
if render_ok "${AV_K8S[@]}" --set autoVersioning.kubernetes.networkPolicy.enabled=true \
    --set 'autoVersioning.kubernetes.networkPolicy.egress[0].to[0].ipBlock.cidr=10.0.0.0/8'; then
    assert_json "$(manifests_json "$AV_NETPOL | .spec")" '.egress' '[{"to":[{"ipBlock":{"cidr":"10.0.0.0/8"}}]}]'
fi

test_case "No NetworkPolicy for the Jobs when the post-processing is disabled"
if render_ok --set autoVersioning.kubernetes.networkPolicy.enabled=true; then
    assert_equals "NetworkPolicy" "$(manifests "$AV_NETPOL | .kind")" ""
fi

test_case "The notes warn when the post-processing is enabled without allowed images"
render_notes "${AV_K8S[@]}"
if ! grep -qF "autoVersioning.kubernetes.allowed.images is empty" "$TMP/notes.txt"; then
    fail "no warning about the empty allowed images in the notes"
fi
render_notes "${AV_K8S[@]}" --set 'autoVersioning.kubernetes.allowed.images[0]=busybox:*'
if grep -qF "allowed.images is empty" "$TMP/notes.txt"; then
    fail "warning about the empty allowed images while some are allowed"
fi

echo "License key"

LICENSE_ES='select(.kind == "ExternalSecret" and .metadata.name == "ontrack-ontrack-license-external-secret")'

test_case "A license key is required"
render_fails_with "A license key is required: set ontrack.config.license.key or ontrack.config.license.existingSecret. A free personal key can be requested at https://yontrack.com/free." \
    --set ontrack.config.license.key=

test_case "The license key is a plain value by default"
if render_ok --set ontrack.config.license.key=my-key; then
    assert_equals "License env" "$(ontrack_env '^ONTRACK_CONFIG_LICENSE_KEY$')" "ONTRACK_CONFIG_LICENSE_KEY=my-key"
    assert_equals "License ExternalSecret" "$(manifests "$LICENSE_ES | .kind")" ""
fi

test_case "The license key is read from an existing Secret"
if render_ok --set ontrack.config.license.existingSecret=yontrack-license; then
    assert_equals "License env" "$(ontrack_env '^ONTRACK_CONFIG_LICENSE_KEY$')" "ONTRACK_CONFIG_LICENSE_KEY=yontrack-license:key"
    assert_equals "License ExternalSecret" "$(manifests "$LICENSE_ES | .kind")" ""
fi

test_case "The key of the license key in the existing Secret can be changed"
if render_ok --set ontrack.config.license.existingSecret=yontrack-license --set ontrack.config.license.existingSecretKey=license; then
    assert_equals "License env" "$(ontrack_env '^ONTRACK_CONFIG_LICENSE_KEY$')" "ONTRACK_CONFIG_LICENSE_KEY=yontrack-license:license"
fi

test_case "The license Secret can be created by an ExternalSecret"
if render_ok --set ontrack.config.license.existingSecret=yontrack-license --set ontrack.config.license.existingSecretKey=license \
    --set ontrack.config.license.external.enabled=true --set ontrack.config.license.external.store.key=licenseKey; then
    assert_equals "License env" "$(ontrack_env '^ONTRACK_CONFIG_LICENSE_KEY$')" "ONTRACK_CONFIG_LICENSE_KEY=yontrack-license:license"
    assert_json "$(manifests_json "$LICENSE_ES | .spec")" '.' \
        '{"refreshInterval":"6h","secretStoreRef":{"name":"vault-backend","kind":"ClusterSecretStore"},"target":{"name":"yontrack-license"},"data":[{"secretKey":"license","remoteRef":{"key":"ontrack/license","property":"licenseKey","conversionStrategy":"Default","decodingStrategy":"None","metadataPolicy":"None"}}]}'
fi

test_case "The ExternalSecret of the license key needs the name of the Secret"
render_fails_with "ontrack.config.license.existingSecret is required when ontrack.config.license.external.enabled is true" \
    --set ontrack.config.license.external.enabled=true

echo "Service annotations"

# Service annotations per component (#212)
SVC_ONTRACK='select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart")'
SVC_UI='select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart-ui")'
SVC_KEYCLOAK='select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart-keycloak")'
SVC_KEYCLOAK_PG='select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart-keycloak-postgres")'
SVC_MGT='select(.kind == "Service" and .metadata.name == "ontrack-yontrack-chart-management")'

test_case "No annotations on the Services by default"
if render_ok; then
    for svc in "$SVC_ONTRACK" "$SVC_UI" "$SVC_KEYCLOAK" "$SVC_KEYCLOAK_PG"; do
        assert_equals "annotations of $svc" "$(manifests_json "$svc | .metadata.annotations")" "null"
    done
fi

test_case "The root Service annotations apply to all the Services"
if render_ok --set service.annotations.team=yontrack; then
    for svc in "$SVC_ONTRACK" "$SVC_UI" "$SVC_KEYCLOAK" "$SVC_KEYCLOAK_PG"; do
        assert_equals "annotations of $svc" "$(manifests_json "$svc | .metadata.annotations")" '{"team":"yontrack"}'
    done
fi

test_case "The Service annotations of a component apply to its own Service only"
if render_ok --set ontrack.service.annotations.backend=b \
    --set ontrack.ui.service.annotations.ui=u \
    --set auth.keycloak.service.annotations.keycloak=k; then
    assert_equals "backend" "$(manifests_json "$SVC_ONTRACK | .metadata.annotations")" '{"backend":"b"}'
    assert_equals "UI" "$(manifests_json "$SVC_UI | .metadata.annotations")" '{"ui":"u"}'
    assert_equals "Keycloak" "$(manifests_json "$SVC_KEYCLOAK | .metadata.annotations")" '{"keycloak":"k"}'
    assert_equals "Keycloak database" "$(manifests_json "$SVC_KEYCLOAK_PG | .metadata.annotations")" "null"
fi

test_case "The Service annotations of a component are merged over the root ones and win on a same key"
if render_ok --set service.annotations.team=yontrack --set service.annotations.check=/ \
    --set ontrack.service.annotations.check=/manage/health/readiness \
    --set ontrack.ui.service.annotations.ui=u \
    --set auth.keycloak.service.annotations.check=/keycloak/health/ready; then
    assert_json "$(manifests_json "$SVC_ONTRACK | .metadata.annotations")" '.' '{"check":"/manage/health/readiness","team":"yontrack"}'
    assert_json "$(manifests_json "$SVC_UI | .metadata.annotations")" '.' '{"check":"/","team":"yontrack","ui":"u"}'
    assert_json "$(manifests_json "$SVC_KEYCLOAK | .metadata.annotations")" '.' '{"check":"/keycloak/health/ready","team":"yontrack"}'
    assert_json "$(manifests_json "$SVC_KEYCLOAK_PG | .metadata.annotations")" '.' '{"check":"/","team":"yontrack"}'
fi

test_case "The ArgoCD sync-wave of the backend Service is forced with zero-downtime upgrades"
if render_ok "${ZDU[@]}" --set 'ontrack.service.annotations.argocd\.argoproj\.io/sync-wave=5' \
    --set ontrack.service.annotations.backend=b; then
    assert_json "$(manifests_json "$SVC_ONTRACK | .metadata.annotations")" '.' '{"argocd.argoproj.io/sync-wave":"0","backend":"b"}'
fi

test_case "The management Service keeps its own annotations only"
if render_ok --set management.service.specific=true --set service.annotations.team=yontrack \
    --set ontrack.service.annotations.backend=b --set management.service.annotations.mgt=m; then
    assert_json "$(manifests_json "$SVC_MGT | .metadata.annotations")" '.' '{"mgt":"m"}'
fi

echo "AI assistant"

# Values of the AI assistant (#222)
AI_JOB='select(.kind == "Job" and (.metadata.name | test("contract-migrations")))'

test_case "Nothing about the AI assistant by default"
if render_ok; then
    assert_equals "AI env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_AI_')" ""
fi

# The AI assistant enabled on the Anthropic API, with its key in an existing Secret
AI=(--set ontrack.ai.enabled=true --set ontrack.ai.provider=anthropic --set 'ontrack.ai.models={claude-sonnet-4-5}'
    --set ontrack.ai.anthropic.apiKey.existingSecret=yontrack-ai)

test_case "The AI assistant on the Anthropic API reads its key from an existing Secret"
if render_ok "${AI[@]}"; then
    assert_equals "AI env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_AI_' | sort | tr '\n' ' ')" \
        "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_API_KEY=yontrack-ai:api-key ONTRACK_CONFIG_EXTENSION_AI_ENABLED=true ONTRACK_CONFIG_EXTENSION_AI_MODELS=claude-sonnet-4-5 ONTRACK_CONFIG_EXTENSION_AI_PROVIDER=anthropic "
fi

test_case "The default model, the timeouts and the caps of the AI assistant are rendered when set"
if render_ok "${AI[@]}" --set 'ontrack.ai.models={claude-sonnet-4-5,claude-haiku-4-5}' --set ontrack.ai.defaultModel=claude-haiku-4-5 \
    --set ontrack.ai.timeout=60 --set ontrack.ai.maxRetries=0 --set ontrack.ai.sessionRetention=7 --set ontrack.ai.turnTimeout=15 \
    --set ontrack.ai.caps.maxTurnsPerSession=10 --set ontrack.ai.caps.maxToolCallsPerTurn=5 --set ontrack.ai.caps.maxTokensPerTurn=100000 \
    --set ontrack.ai.caps.dailyTokenBudget=3000000 --set ontrack.ai.caps.toolResultMaxSize=10000 \
    --set ontrack.ai.caps.maxMessageLength=2000 --set ontrack.ai.caps.maxReplyLength=3000 --set ontrack.ai.anthropic.maxTokens=8192; then
    assert_equals "AI env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_AI_' | grep -v -e _ENABLED= -e _PROVIDER= -e _API_KEY= | sort | tr '\n' ' ')" \
        "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_MAX_TOKENS=8192 ONTRACK_CONFIG_EXTENSION_AI_DAILY_TOKEN_BUDGET=3000000 ONTRACK_CONFIG_EXTENSION_AI_DEFAULT_MODEL=claude-haiku-4-5 ONTRACK_CONFIG_EXTENSION_AI_MAX_MESSAGE_LENGTH=2000 ONTRACK_CONFIG_EXTENSION_AI_MAX_REPLY_LENGTH=3000 ONTRACK_CONFIG_EXTENSION_AI_MAX_RETRIES=0 ONTRACK_CONFIG_EXTENSION_AI_MAX_TOKENS_PER_TURN=100000 ONTRACK_CONFIG_EXTENSION_AI_MAX_TOOL_CALLS_PER_TURN=5 ONTRACK_CONFIG_EXTENSION_AI_MAX_TURNS_PER_SESSION=10 ONTRACK_CONFIG_EXTENSION_AI_MODELS=claude-sonnet-4-5,claude-haiku-4-5 ONTRACK_CONFIG_EXTENSION_AI_SESSION_RETENTION=7 ONTRACK_CONFIG_EXTENSION_AI_TIMEOUT=60 ONTRACK_CONFIG_EXTENSION_AI_TOOL_RESULT_MAX_SIZE=10000 ONTRACK_CONFIG_EXTENSION_AI_TURN_TIMEOUT=15 "
fi

test_case "The contract migrations Job has nothing about the AI assistant"
if render_ok "${AI[@]}" "${ZDU[@]}"; then
    assert_equals "Job exists" "$(manifests "$AI_JOB | .kind")" "Job"
    assert_equals "AI env of the Job" "$(manifests "$AI_JOB | .spec.template.spec.containers[].env[] | select(.name | test(\"^ONTRACK_CONFIG_EXTENSION_AI_\")) | .name")" ""
fi

test_case "The large numbers of the AI assistant from a values file are rendered as integers"
cat > "$TMP/ai-caps.yaml" <<'YAML'
ontrack:
  ai:
    caps:
      dailyTokenBudget: 3000000
      maxTokensPerTurn: 1500000
YAML
if render_ok "${AI[@]}" -f "$TMP/ai-caps.yaml"; then
    assert_equals "AI env" "$(ontrack_env '_(DAILY_TOKEN_BUDGET|MAX_TOKENS_PER_TURN)$' | sort | tr '\n' ' ')" \
        "ONTRACK_CONFIG_EXTENSION_AI_DAILY_TOKEN_BUDGET=3000000 ONTRACK_CONFIG_EXTENSION_AI_MAX_TOKENS_PER_TURN=1500000 "
fi

# Only the variables of a provider, without the shared ones
ai_provider_env() {
    ontrack_env '^ONTRACK_CONFIG_EXTENSION_AI_' | grep -v -e _ENABLED= -e _PROVIDER= -e _MODELS= | sort | tr '\n' ' '
}

FOUNDRY=(--set ontrack.ai.anthropic.variant=FOUNDRY --set ontrack.ai.anthropic.foundry.resource=my-foundry)

test_case "Claude on Foundry with an API key"
if render_ok "${AI[@]}" "${FOUNDRY[@]}"; then
    assert_equals "AI env" "$(ai_provider_env)" \
        "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_API_KEY=yontrack-ai:api-key ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_AUTHENTICATION=API_KEY ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_RESOURCE=my-foundry ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_VARIANT=FOUNDRY "
fi

test_case "Claude on Foundry through its base URL"
if render_ok "${AI[@]}" --set ontrack.ai.anthropic.variant=FOUNDRY \
    --set ontrack.ai.anthropic.baseUrl=https://my-foundry.services.ai.azure.com/anthropic; then
    assert_equals "AI env" "$(ai_provider_env)" \
        "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_API_KEY=yontrack-ai:api-key ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_BASE_URL=https://my-foundry.services.ai.azure.com/anthropic ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_AUTHENTICATION=API_KEY ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_VARIANT=FOUNDRY "
fi

ENTRA=(--set ontrack.ai.enabled=true --set ontrack.ai.provider=anthropic --set 'ontrack.ai.models={my-claude}' "${FOUNDRY[@]}"
    --set ontrack.ai.anthropic.foundry.authentication=ENTRA_ID
    --set ontrack.ai.anthropic.foundry.entraId.tenantId=my-tenant --set ontrack.ai.anthropic.foundry.entraId.clientId=my-client)

test_case "Claude on Foundry with Entra ID and a client secret"
if render_ok "${ENTRA[@]}" --set ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret=yontrack-entra; then
    assert_equals "AI env" "$(ai_provider_env)" \
        "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_AUTHENTICATION=ENTRA_ID ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_ENTRA_ID_CLIENT_ID=my-client ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_ENTRA_ID_CLIENT_SECRET=yontrack-entra:client-secret ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_ENTRA_ID_TENANT_ID=my-tenant ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_RESOURCE=my-foundry ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_VARIANT=FOUNDRY "
    assert_equals "Workload identity label" "$(manifests "$ONTRACK | .spec.template.metadata.labels[\"azure.workload.identity/use\"]")" "null"
fi

test_case "Claude on Foundry with Entra ID and a workload identity"
if render_ok "${ENTRA[@]}" --set ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled=true \
    --set ontrack.ai.anthropic.foundry.entraId.authorityHost=https://login.microsoftonline.us; then
    assert_equals "AI env" "$(ai_provider_env)" \
        "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_AUTHENTICATION=ENTRA_ID ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_ENTRA_ID_AUTHORITY_HOST=https://login.microsoftonline.us ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_ENTRA_ID_CLIENT_ID=my-client ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_ENTRA_ID_FEDERATED_TOKEN_FILE=/var/run/secrets/azure/tokens/azure-identity-token ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_ENTRA_ID_TENANT_ID=my-tenant ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_FOUNDRY_RESOURCE=my-foundry ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_VARIANT=FOUNDRY "
    assert_equals "Workload identity label" "$(manifests "$ONTRACK | .spec.template.metadata.labels[\"azure.workload.identity/use\"]")" "true"
    assert_equals "Selector unchanged" "$(manifests "$ONTRACK | .spec.selector.matchLabels[\"azure.workload.identity/use\"]")" "null"
fi

test_case "Bedrock takes its credentials from the identity of the pod: no secret"
if render_ok --set ontrack.ai.enabled=true --set ontrack.ai.provider=bedrock \
    --set 'ontrack.ai.models={eu.anthropic.claude-sonnet-4-5-20250929-v1:0}' --set ontrack.ai.bedrock.region=eu-west-1 \
    --set ontrack.ai.bedrock.endpoint=https://vpce-1.bedrock-runtime.eu-west-1.vpce.amazonaws.com --set ontrack.ai.bedrock.maxTokens=2048 \
    --set ontrack.ai.anthropic.apiKey.existingSecret=ignored; then
    assert_equals "AI env" "$(ai_provider_env)" \
        "ONTRACK_CONFIG_EXTENSION_AI_BEDROCK_ENDPOINT=https://vpce-1.bedrock-runtime.eu-west-1.vpce.amazonaws.com ONTRACK_CONFIG_EXTENSION_AI_BEDROCK_MAX_TOKENS=2048 ONTRACK_CONFIG_EXTENSION_AI_BEDROCK_REGION=eu-west-1 "
    assert_equals "Models" "$(ontrack_env '_AI_MODELS$')" "ONTRACK_CONFIG_EXTENSION_AI_MODELS=eu.anthropic.claude-sonnet-4-5-20250929-v1:0"
fi

OPENAI=(--set ontrack.ai.enabled=true --set ontrack.ai.provider=openai-compatible --set 'ontrack.ai.models={gpt-4.1}'
    --set ontrack.ai.openaiCompatible.baseUrl=https://api.openai.com/v1)

test_case "An OpenAI-compatible provider reads its key from an existing Secret"
if render_ok "${OPENAI[@]}" --set ontrack.ai.openaiCompatible.apiKey.existingSecret=yontrack-openai --set ontrack.ai.openaiCompatible.apiKey.existingSecretKey=key; then
    assert_equals "AI env" "$(ai_provider_env)" \
        "ONTRACK_CONFIG_EXTENSION_AI_OPENAI_COMPATIBLE_API_KEY=yontrack-openai:key ONTRACK_CONFIG_EXTENSION_AI_OPENAI_COMPATIBLE_BASE_URL=https://api.openai.com/v1 "
fi

test_case "An OpenAI-compatible provider without a key"
if render_ok "${OPENAI[@]}" --set ontrack.ai.openaiCompatible.baseUrl=http://ollama:11434/v1; then
    assert_equals "AI env" "$(ai_provider_env)" "ONTRACK_CONFIG_EXTENSION_AI_OPENAI_COMPATIBLE_BASE_URL=http://ollama:11434/v1 "
fi

test_case "Claude on Foundry with Entra ID does not render the API key"
if render_ok "${ENTRA[@]}" --set ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled=true \
    --set ontrack.ai.anthropic.apiKey.existingSecret=yontrack-ai; then
    assert_equals "API key" "$(ontrack_env '_ANTHROPIC_API_KEY$')" ""
fi

test_case "The AI variables set in ontrack.env or ontrack.envMap are not written by the chart"
if render_ok "${AI[@]}" --set ontrack.ai.timeout=9 \
    --set ontrack.env[0].name=ONTRACK_CONFIG_EXTENSION_AI_TIMEOUT --set ontrack.env[0].value=30 \
    --set ontrack.envMap.ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_API_KEY=from-env-map; then
    assert_equals "Timeout" "$(ontrack_env '_AI_TIMEOUT$')" "ONTRACK_CONFIG_EXTENSION_AI_TIMEOUT=30"
    assert_equals "API key" "$(ontrack_env '_ANTHROPIC_API_KEY$')" "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_API_KEY=from-env-map"
fi

test_case "The models of the AI assistant are trimmed, like Yontrack does"
if render_ok "${AI[@]}" --set 'ontrack.ai.models={ a, b }' --set ontrack.ai.defaultModel=b; then
    assert_equals "Models" "$(ontrack_env '_AI_MODELS$')" "ONTRACK_CONFIG_EXTENSION_AI_MODELS=a,b"
fi

test_case "An enabled AI assistant needs a provider"
render_fails_with "ontrack.ai.provider must be anthropic, bedrock or openai-compatible when ontrack.ai.enabled is true" \
    "${AI[@]}" --set ontrack.ai.provider=

test_case "An enabled AI assistant needs models"
render_fails_with "ontrack.ai.models is required when ontrack.ai.enabled is true" "${AI[@]}" --set 'ontrack.ai.models=null'

test_case "Several models need a default one"
render_fails_with "ontrack.ai.defaultModel is required when ontrack.ai.models lists several" \
    "${AI[@]}" --set 'ontrack.ai.models={a,b}'

test_case "The default model must be one of the models"
render_fails_with "ontrack.ai.defaultModel (c) must be one of ontrack.ai.models" \
    "${AI[@]}" --set 'ontrack.ai.models={a,b}' --set ontrack.ai.defaultModel=c

test_case "The Anthropic API needs the Secret of its key"
render_fails_with "ontrack.ai.anthropic.apiKey.existingSecret is required" "${AI[@]}" --set ontrack.ai.anthropic.apiKey.existingSecret=

test_case "Claude on Foundry needs exactly one of its resource and a base URL"
render_fails_with "exactly one of ontrack.ai.anthropic.foundry.resource and ontrack.ai.anthropic.baseUrl must be set" \
    "${AI[@]}" --set ontrack.ai.anthropic.variant=FOUNDRY
render_fails_with "exactly one of ontrack.ai.anthropic.foundry.resource and ontrack.ai.anthropic.baseUrl must be set" \
    "${AI[@]}" "${FOUNDRY[@]}" --set ontrack.ai.anthropic.baseUrl=https://my-foundry.services.ai.azure.com/anthropic

test_case "Entra ID needs a tenant and a client"
render_fails_with "ontrack.ai.anthropic.foundry.entraId.tenantId and clientId are required" \
    "${ENTRA[@]}" --set ontrack.ai.anthropic.foundry.entraId.tenantId= --set ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled=true

test_case "Entra ID needs exactly one of a client secret and a workload identity"
render_fails_with "exactly one of ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret and ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled must be set" \
    "${ENTRA[@]}"
render_fails_with "exactly one of ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret and ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled must be set" \
    "${ENTRA[@]}" --set ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret=s --set ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled=true

test_case "Bedrock needs a region"
render_fails_with "ontrack.ai.bedrock.region is required" \
    --set ontrack.ai.enabled=true --set ontrack.ai.provider=bedrock --set 'ontrack.ai.models={m}'

test_case "An OpenAI-compatible provider needs a base URL"
render_fails_with "ontrack.ai.openaiCompatible.baseUrl is required" "${OPENAI[@]}" --set ontrack.ai.openaiCompatible.baseUrl=

test_case "A disabled AI assistant is not checked"
render_ok --set ontrack.ai.provider=bedrock

AI_ES='select(.kind == "ExternalSecret" and (.metadata.name | test("-ontrack-ai-")))'

test_case "No ExternalSecret for the AI assistant by default, nor when it is disabled"
if render_ok --set ontrack.ai.anthropic.apiKey.existingSecret=yontrack-ai --set ontrack.ai.anthropic.apiKey.external.enabled=true; then
    assert_equals "AI ExternalSecrets" "$(manifests "$AI_ES | .metadata.name")" ""
fi

test_case "The API key of the Anthropic API can be created by an ExternalSecret"
if render_ok "${AI[@]}" --set ontrack.ai.anthropic.apiKey.external.enabled=true; then
    assert_equals "API key env" "$(ontrack_env '_ANTHROPIC_API_KEY$')" "ONTRACK_CONFIG_EXTENSION_AI_ANTHROPIC_API_KEY=yontrack-ai:api-key"
    assert_equals "AI ExternalSecrets" "$(manifests "$AI_ES | .metadata.name")" "ontrack-ontrack-ai-anthropic-api-key-external-secret"
    assert_json "$(manifests_json "$AI_ES | .spec")" '.' \
        '{"refreshInterval":"6h","secretStoreRef":{"name":"vault-backend","kind":"ClusterSecretStore"},"target":{"name":"yontrack-ai"},"data":[{"secretKey":"api-key","remoteRef":{"key":"ontrack/ai","property":"api-key","conversionStrategy":"Default","decodingStrategy":"None","metadataPolicy":"None"}}]}'
fi

test_case "The store of the ExternalSecret of an AI credential can be changed"
if render_ok "${AI[@]}" --set ontrack.ai.anthropic.apiKey.existingSecretKey=key --set ontrack.ai.anthropic.apiKey.external.enabled=true \
    --set ontrack.ai.anthropic.apiKey.external.refreshInterval=1h --set ontrack.ai.anthropic.apiKey.external.store.name=aws \
    --set ontrack.ai.anthropic.apiKey.external.store.kind=SecretStore --set ontrack.ai.anthropic.apiKey.external.store.path=prod/anthropic \
    --set ontrack.ai.anthropic.apiKey.external.store.key=apiKey; then
    assert_json "$(manifests_json "$AI_ES | .spec")" '.' \
        '{"refreshInterval":"1h","secretStoreRef":{"name":"aws","kind":"SecretStore"},"target":{"name":"yontrack-ai"},"data":[{"secretKey":"key","remoteRef":{"key":"prod/anthropic","property":"apiKey","conversionStrategy":"Default","decodingStrategy":"None","metadataPolicy":"None"}}]}'
fi

test_case "The client secret of Entra ID can be created by an ExternalSecret, and the unused API key gets none"
if render_ok "${ENTRA[@]}" --set ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret=yontrack-entra \
    --set ontrack.ai.anthropic.foundry.entraId.clientSecret.external.enabled=true \
    --set ontrack.ai.anthropic.apiKey.existingSecret=yontrack-ai --set ontrack.ai.anthropic.apiKey.external.enabled=true; then
    assert_equals "AI ExternalSecrets" "$(manifests "$AI_ES | .metadata.name")" "ontrack-ontrack-ai-foundry-client-secret-external-secret"
    assert_json "$(manifests_json "$AI_ES | .spec | [.target.name, .data[0].secretKey, .data[0].remoteRef.property]")" '.' '["yontrack-entra","client-secret","client-secret"]'
fi

test_case "No ExternalSecret for Entra ID with a workload identity"
if render_ok "${ENTRA[@]}" --set ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled=true \
    --set ontrack.ai.anthropic.foundry.entraId.clientSecret.external.enabled=true; then
    assert_equals "AI ExternalSecrets" "$(manifests "$AI_ES | .metadata.name")" ""
fi

test_case "The key of an OpenAI-compatible provider can be created by an ExternalSecret"
if render_ok "${OPENAI[@]}" --set ontrack.ai.openaiCompatible.apiKey.existingSecret=yontrack-openai \
    --set ontrack.ai.openaiCompatible.apiKey.external.enabled=true; then
    assert_equals "AI ExternalSecrets" "$(manifests "$AI_ES | .metadata.name")" "ontrack-ontrack-ai-openai-compatible-api-key-external-secret"
    assert_equals "API key env" "$(ontrack_env '_OPENAI_COMPATIBLE_API_KEY$')" "ONTRACK_CONFIG_EXTENSION_AI_OPENAI_COMPATIBLE_API_KEY=yontrack-openai:api-key"
fi

test_case "The ExternalSecret of an AI credential needs the name of the Secret"
render_fails_with "ontrack.ai.openaiCompatible.apiKey.existingSecret is required when ontrack.ai.openaiCompatible.apiKey.external.enabled is true" \
    "${OPENAI[@]}" --set ontrack.ai.openaiCompatible.apiKey.external.enabled=true

test_case "The schema refuses an API key given as a plain value"
render_fails_with "apiKey" "${AI[@]}" --set ontrack.ai.anthropic.apiKey=sk-plain

test_case "The schema refuses an unknown provider kind"
render_fails_with "provider" --set ontrack.ai.provider=gemini

test_case "The schema refuses an unknown value of the AI assistant"
render_fails_with "dailyBudget" --set ontrack.ai.caps.dailyBudget=10

test_case "The schema refuses a cap which is not a positive integer"
render_fails_with "maxTurnsPerSession" --set ontrack.ai.caps.maxTurnsPerSession=0

echo "MCP server"

# Values of the MCP server (#224)
MCP=(--set ontrack.mcp.enabled=true)
MCP_INGRESS=ontrack-yontrack-chart-mcp
CASC_MAP='select(.kind == "ConfigMap" and .metadata.name == "ontrack-yontrack-chart-casc") | .data["casc.yaml"]'
USERS_JOB='select(.kind == "Job" and (.metadata.name | test("-keycloak-users$")))'

test_case "Nothing about the MCP server by default"
if render_ok; then
    assert_equals "MCP env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_')" ""
    assert_equals "MCP Ingress" "$(manifests "$(ingress_named "$MCP_INGRESS") | .metadata.name")" ""
    assert_equals "MCP paths" "$(manifests 'select(.kind == "Ingress") | .spec.rules[].http.paths[] | select(.path | test("^/(mcp|\\.well-known)")) | .path')" ""
    assert_equals "MCP client" "$(mcp_client)" ""
    assert_equals "users job" "$(manifests "$USERS_JOB | .metadata.name")" ""
    assert_equals "CasC" "$(manifests "$CASC_MAP")" ""
fi

test_case "The MCP server is enabled by its property, without the AI assistant"
if render_ok "${MCP[@]}"; then
    assert_equals "MCP env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_')" "ONTRACK_CONFIG_EXTENSION_MCP_ENABLED=true"
    assert_equals "AI env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_AI_')" ""
fi

test_case "The MCP paths have their own Ingress, to the backend, without buffering"
if render_ok "${MCP[@]}"; then
    assert_equals "MCP paths" "$(ingress_paths "$MCP_INGRESS")" \
        "/mcp Exact ontrack-yontrack-chart:8080
/.well-known/oauth-protected-resource Exact ontrack-yontrack-chart:8080
/.well-known/oauth-protected-resource/mcp Exact ontrack-yontrack-chart:8080
/.well-known/oauth-authorization-server Exact ontrack-yontrack-chart:8080
/oauth/register Exact ontrack-yontrack-chart:8080
/oauth/token Exact ontrack-yontrack-chart:8080
/oauth/revoke Exact ontrack-yontrack-chart:8080"
    assert_equals "MCP annotations" "$(manifests "$(ingress_named "$MCP_INGRESS") | .metadata.annotations | to_entries | map(.key + \"=\" + .value) | join(\" \")")" \
        "nginx.ingress.kubernetes.io/proxy-buffering=off"
    assert_equals "main paths" "$(ingress_paths ontrack-yontrack-chart | cut -d' ' -f1 | tr '\n' ' ')" \
        "/keycloak /graphql /hook /rest/extension/audit-trail / "
    assert_equals "main annotations" "$(manifests "$(ingress_named ontrack-yontrack-chart) | .metadata.annotations | to_json(0)")" "null"
    assert_management_not_routed 8800
fi

test_case "The MCP paths follow the service port"
if render_ok "${MCP[@]}" --set service.port=9090; then
    assert_equals "/mcp" "$(ingress_paths "$MCP_INGRESS" | head -1)" "/mcp Exact ontrack-yontrack-chart:9090"
fi

test_case "No MCP Ingress without Ingress"
if render_ok "${MCP[@]}" "${OIDC[@]}" --set ingress.enabled=false; then
    assert_equals "Ingresses" "$(manifests 'select(.kind == "Ingress") | .metadata.name')" ""
    assert_equals "MCP env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_ENABLED$')" "ONTRACK_CONFIG_EXTENSION_MCP_ENABLED=true"
fi

test_case "The MCP Ingress can be disabled, the MCP paths being then served by the main Ingress"
if render_ok "${MCP[@]}" --set ontrack.mcp.ingress.dedicated=false; then
    assert_equals "Ingresses" "$(manifests '[select(.kind == "Ingress") | .metadata.name] | join(" ")')" "ontrack-yontrack-chart-uploads ontrack-yontrack-chart"
    assert_equals "main paths" "$(ingress_paths ontrack-yontrack-chart | tr '\n' ',')" \
        "/keycloak Prefix ontrack-yontrack-chart-keycloak:8080,/graphql Prefix ontrack-yontrack-chart:8080,/hook Prefix ontrack-yontrack-chart:8080,/mcp Exact ontrack-yontrack-chart:8080,/.well-known/oauth-protected-resource Exact ontrack-yontrack-chart:8080,/.well-known/oauth-protected-resource/mcp Exact ontrack-yontrack-chart:8080,/.well-known/oauth-authorization-server Exact ontrack-yontrack-chart:8080,/oauth/register Exact ontrack-yontrack-chart:8080,/oauth/token Exact ontrack-yontrack-chart:8080,/oauth/revoke Exact ontrack-yontrack-chart:8080,/rest/extension/audit-trail Prefix ontrack-yontrack-chart:8080,/ Prefix ontrack-yontrack-chart-ui:3000,"
    assert_equals "main annotations" "$(manifests "$(ingress_named ontrack-yontrack-chart) | .metadata.annotations | to_json(0)")" "null"
fi

test_case "The MCP Ingress shares the class, host, TLS and annotations of the main Ingress, except the certificate issuance"
if render_ok "${MCP[@]}" --set ingress.ingressClassName=nginx --set ingress.host=yontrack.example.com --set ingress.tls.secretName=yontrack-tls \
    --set-string 'ingress.annotations.nginx\.ingress\.kubernetes\.io/whitelist-source-range=10.0.0.0/8' \
    --set-string 'ingress.annotations.cert-manager\.io/cluster-issuer=letsencrypt' \
    --set-string 'ingress.annotations.kubernetes\.io/tls-acme=true'; then
    INGRESS_SPEC='.spec.ingressClassName + " " + .spec.rules[0].host + " " + (.spec.tls | to_json(0))'
    assert_equals "class, host & TLS" \
        "$(manifests "$(ingress_named "$MCP_INGRESS") | $INGRESS_SPEC")" \
        "$(manifests "$(ingress_named ontrack-yontrack-chart) | $INGRESS_SPEC")"
    assert_equals "MCP annotations" "$(manifests "$(ingress_named "$MCP_INGRESS") | .metadata.annotations | to_entries | map(.key + \"=\" + .value) | sort | join(\" \")")" \
        "nginx.ingress.kubernetes.io/proxy-buffering=off nginx.ingress.kubernetes.io/whitelist-source-range=10.0.0.0/8"
fi

test_case "The MCP annotations override the default one, for other ingress controllers"
if render_ok "${MCP[@]}" --set-string 'ontrack.mcp.ingress.annotations.nginx\.ingress\.kubernetes\.io/proxy-buffering=on' \
    --set-string 'ontrack.mcp.ingress.annotations.traefik\.ingress\.kubernetes\.io/router\.middlewares=yontrack-mcp@kubernetescrd'; then
    assert_equals "buffering" "$(ingress_annotation "$MCP_INGRESS" nginx.ingress.kubernetes.io/proxy-buffering)" "on"
    assert_equals "extra annotation" "$(ingress_annotation "$MCP_INGRESS" traefik.ingress.kubernetes.io/router.middlewares)" "yontrack-mcp@kubernetescrd"
fi

test_case "The allowed origins of the MCP server are rendered when set"
if render_ok "${MCP[@]}" --set 'ontrack.mcp.allowedOrigins={https://inspector.example.com,http://localhost:6274}'; then
    assert_equals "allowed origins" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_ALLOWED_ORIGINS$')" \
        "ONTRACK_CONFIG_EXTENSION_MCP_ALLOWED_ORIGINS=https://inspector.example.com,http://localhost:6274"
fi

test_case "The MCP variables set in ontrack.env or ontrack.envMap are not written by the chart"
if render_ok "${MCP[@]}" --set 'ontrack.mcp.allowedOrigins={https://inspector.example.com}' \
    --set ontrack.envMap.ONTRACK_CONFIG_EXTENSION_MCP_ALLOWED_ORIGINS_0=https://other.example.com \
    --set 'ontrack.env[0].name=ONTRACK_CONFIG_EXTENSION_MCP_ENABLED' --set-string 'ontrack.env[0].value=false'; then
    assert_equals "MCP env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_' | sort | tr '\n' ' ')" \
        "ONTRACK_CONFIG_EXTENSION_MCP_ALLOWED_ORIGINS=https://inspector.example.com ONTRACK_CONFIG_EXTENSION_MCP_ALLOWED_ORIGINS_0=https://other.example.com ONTRACK_CONFIG_EXTENSION_MCP_ENABLED=false "
fi

test_case "The contract migrations Job has nothing about the MCP server"
if render_ok "${MCP[@]}" "${ZDU[@]}"; then
    assert_equals "MCP env of the Job" "$(manifests "$AI_JOB | .spec.template.spec.containers[].env[] | select(.name | test(\"^ONTRACK_CONFIG_EXTENSION_MCP_\")) | .name")" ""
fi

test_case "The ceiling of the MCP server is left to the settings of Yontrack by default"
if render_ok "${MCP[@]}"; then
    assert_equals "CasC" "$(manifests "$CASC_MAP")" ""
    assert_equals "CasC locations" "$(ontrack_env '^ONTRACK_CONFIG_CASC_LOCATIONS$')" ""
fi

test_case "The ceiling of the MCP server is rendered in the CasC when set"
for case in read-only:READ_ONLY confirm:CONFIRM auto:AUTO; do
    if render_ok "${MCP[@]}" --set "ontrack.mcp.ceiling=${case%%:*}"; then
        assert_equals "CasC for ${case%%:*}" "$(manifests "$CASC_MAP" | yq -o json -I0 '.')" \
            "{\"ontrack\":{\"config\":{\"settings\":{\"agent-write-modes\":{\"mcp\":\"${case##*:}\"}}}}}"
        assert_equals "CasC locations" "$(ontrack_env '^ONTRACK_CONFIG_CASC_LOCATIONS$')" "ONTRACK_CONFIG_CASC_LOCATIONS=file:///var/ontrack/casc/values"
        assert_equals "CasC volume" "$(manifests "$ONTRACK | .spec.template.spec.volumes[] | select(.name == \"casc-values\") | .configMap.name")" "ontrack-yontrack-chart-casc"
    fi
done

test_case "The ceiling of the MCP server is merged with the casc value"
if render_ok "${MCP[@]}" --set ontrack.mcp.ceiling=auto --set casc.ontrack.config.settings.home-page.maxBranches=10; then
    assert_equals "CasC" "$(manifests "$CASC_MAP" | yq -o json -I0 '.')" \
        '{"ontrack":{"config":{"settings":{"agent-write-modes":{"mcp":"AUTO"},"home-page":{"maxBranches":10}}}}}'
fi

test_case "The ceiling of the MCP server is not rendered when the server is disabled"
if render_ok --set ontrack.mcp.ceiling=auto; then
    assert_equals "CasC" "$(manifests "$CASC_MAP")" ""
fi

test_case "The ceiling of the MCP server cannot also be set in the casc value"
render_fails_with "set by both ontrack.mcp.ceiling and casc.ontrack.config.settings.agent-write-modes" \
    "${MCP[@]}" --set ontrack.mcp.ceiling=auto --set casc.ontrack.config.settings.agent-write-modes.mcp=CONFIRM

test_case "The ceiling of the MCP server needs the CasC"
render_fails_with "it requires ontrack.casc.enabled" "${MCP[@]}" --set ontrack.mcp.ceiling=auto --set ontrack.casc.enabled=false

test_case "The schema refuses an unknown ceiling of the MCP server"
render_fails_with "ceiling" "${MCP[@]}" --set ontrack.mcp.ceiling=AUTO

test_case "The schema refuses an unknown value of the MCP server"
render_fails_with "allowedOrigin" --set ontrack.mcp.allowedOrigin=https://inspector.example.com

test_case "The schema refuses an allowed origin with a path"
render_fails_with "allowedOrigins" --set 'ontrack.mcp.allowedOrigins={https://inspector.example.com/app}'

test_case "Yontrack is the authorization server of the MCP clients: no client in the realm, no users job for them (#226)"
if render_ok "${MCP[@]}"; then
    assert_json "$(realm)" '[.clients[].clientId]' '["yontrack-client"]'
    assert_equals "users job" "$(manifests "$USERS_JOB | .metadata.name")" ""
fi
if render_ok "${MCP[@]}" -f "$LDAP"; then
    assert_equals "MCP client" \
        "$(manifests 'select(.kind == "ConfigMap" and (.metadata.name | test("-keycloak-ldap-template$"))) | .data["ontrack.json.tpl"]' | grep -c 'yontrack-mcp')" "0"
fi

test_case "The OAuth paths of the MCP server are routed with an external identity provider too"
if render_ok "${MCP[@]}" "${OIDC[@]}"; then
    assert_equals "OAuth paths" "$(ingress_paths "$MCP_INGRESS" | grep -c -e '^/oauth/' -e '^/.well-known/oauth-authorization-server ')" "4"
fi

test_case "The authorization of the MCP clients is left to the defaults of Yontrack"
if render_ok "${MCP[@]}"; then
    assert_equals "OAuth env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_')" ""
fi

test_case "The settings of the authorization of the MCP clients are rendered when set"
if render_ok "${MCP[@]}" \
    --set ontrack.mcp.oauth.accessTokenValidity=30m \
    --set ontrack.mcp.oauth.refreshTokenValidity=7d \
    --set ontrack.mcp.oauth.codeValidity=30s \
    --set ontrack.mcp.oauth.cimd.enabled=false \
    --set ontrack.mcp.oauth.dcr.enabled=false \
    --set ontrack.mcp.oauth.dcr.unusedRetention=12h \
    --set 'ontrack.mcp.oauth.allowedRedirectHosts={claude.ai,localhost}'; then
    assert_equals "OAuth env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_' | tr '\n' ' ')" \
        "ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_ACCESS_TOKEN_VALIDITY=30m ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_REFRESH_TOKEN_VALIDITY=7d ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_CODE_VALIDITY=30s ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_CIMD_ENABLED=false ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_DCR_ENABLED=false ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_DCR_UNUSED_RETENTION=12h ONTRACK_CONFIG_EXTENSION_MCP_OAUTH_ALLOWED_REDIRECT_HOSTS=claude.ai,localhost "
fi

test_case "The settings of the authorization of the MCP clients are not rendered when the server is disabled"
if render_ok --set ontrack.mcp.oauth.dcr.enabled=false; then
    assert_equals "OAuth env" "$(ontrack_env '^ONTRACK_CONFIG_EXTENSION_MCP_')" ""
fi

test_case "The schema refuses an unknown setting of the authorization of the MCP clients"
render_fails_with "signingKey" "${MCP[@]}" --set ontrack.mcp.oauth.signingKey=x

test_case "The removed OIDC client of the MCP clients fails the render, with what to do"
render_fails_with "ontrack.mcp.keycloak is removed" "${MCP[@]}" --set ontrack.mcp.keycloak.enabled=false
render_fails_with "ontrack.mcp.keycloak is removed" --set ontrack.mcp.keycloak.clientId=agents

if [ $FAILED -eq 1 ]; then
    echo "Some template tests failed."
    exit 1
else
    echo "All template tests passed."
fi
