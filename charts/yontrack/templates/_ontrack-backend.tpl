{{/*
Names of the variables set in ontrack.env or ontrack.envMap, as a JSON array: the chart does not write those it would
otherwise set (#167, #215)
*/}}
{{- define "ontrack.backend.userEnv" -}}
{{- $userEnv := keys (.Values.ontrack.envMap | default dict) }}
{{- range .Values.ontrack.env }}{{ $userEnv = append $userEnv .name }}{{ end }}
{{- toJson $userEnv }}
{{- end }}

{{/*
Volume mounts of the Yontrack backend container, shared by the Deployment and the contract migrations Job
*/}}
{{- define "ontrack.backend.volumeMounts" -}}
- name: ontrack
  mountPath: /var/ontrack/data
{{- if .Values.ontrack.casc.enabled }}
{{- if .Values.ontrack.casc.map }}
- name: casc
  mountPath: "{{ .Values.ontrack.casc.directory }}/map"
{{- end }}
{{- if .Values.ontrack.casc.secret }}
- name: casc-secret
  mountPath: "{{ .Values.ontrack.casc.directory }}/secret"
{{- end }}
{{- if include "ontrack.casc.values" . }}
- name: casc-values
  mountPath: "{{ .Values.ontrack.casc.directory }}/values"
{{- end }}
{{- end }}
{{- if eq .Values.ontrack.config.key_store "secret" }}
- name: ontrack-key-store
  mountPath: {{ .Values.ontrack.config.secret_key_store.directory | quote }}
  readOnly: true
{{- end }}
{{- range $secret := .Values.ontrack.casc.secrets.names }}
- name: {{ $secret | quote }}
  mountPath: "{{ $.Values.ontrack.casc.secrets.directory }}/{{ $secret }}"
  readOnly: true
{{- end }}
{{- if .Values.ontrack.application_yaml }}
- name: application-yaml
  mountPath: /var/ontrack/config
  readOnly: true
{{- end }}
{{- end }}

{{/*
Environment of the Yontrack backend container, shared by the Deployment and the contract migrations Job
*/}}
{{- define "ontrack.backend.env" -}}
{{- $userEnv := include "ontrack.backend.userEnv" . | fromJsonArray -}}
########################################
# General configuration
########################################
- name: ONTRACK_CONFIG_URL
  value: {{ .Values.ontrack.url | quote }}
- name: PROFILE
  value: {{ .Values.ontrack.profiles | quote }}
########################################
# Application properties
########################################
{{- if .Values.ontrack.application_yaml }}
- name: ONTRACK_ARGS
  value: "--spring.config.location=classpath:/config/application.yml,/var/ontrack/config/application.yaml"
{{- end }}
########################################
# Database configuration
########################################
{{- if .Values.postgresql.local }}
# Bundled database
- name: SPRING_DATASOURCE_URL
  value: "jdbc:postgresql://{{ include "ontrack.postgresql.fullname" . }}-hl:5432/{{ .Values.postgresql.auth.database }}"
- name: SPRING_DATASOURCE_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ include "ontrack.postgresql.fullname" . | quote }}
      key: username
- name: SPRING_DATASOURCE_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "ontrack.postgresql.fullname" . | quote }}
      key: password
# For a managed database, using external environment variables
{{- else if .Values.postgresql.postgresFromEnv }}
# Nothing to be declared here
{{- else }}
# For a managed database, using the URL
- name: SPRING_DATASOURCE_URL
  value: {{ required "When local Postgres service is disabled, the postgresql.postgresqlUrl value must be set" .Values.postgresql.postgresqlUrl | quote }}
- name: SPRING_DATASOURCE_USERNAME
  value: {{ .Values.postgresql.auth.username | quote }}
- name: SPRING_DATASOURCE_PASSWORD
  value: {{ .Values.postgresql.auth.password | quote }}
{{- end }}
{{- if not (has "SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE" $userEnv) }}
# Main connection pool, counted in the connection budget of the bundled Postgres (unless set in ontrack.env or ontrack.envMap)
- name: SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE
  value: {{ .Values.ontrack.database.poolSize | quote }}
{{- end }}
{{- if .Values.ontrack.zeroDowntimeUpgrades }}
# Destructive migrations wait for the previous version to be gone: run by the contract migrations Job
- name: ONTRACK_CONFIG_DATABASE_CONTRACTMIGRATIONS
  value: "deferred"
{{- end }}
########################################
# Key management
########################################
- name: ONTRACK_CONFIG_KEY_STORE
  value: {{ .Values.ontrack.config.key_store | quote }}
{{- if eq .Values.ontrack.config.key_store "secret" }}
- name: ONTRACK_CONFIG_FILE_KEY_STORE_DIRECTORY
  value: {{ .Values.ontrack.config.secret_key_store.directory | quote }}
{{- end }}
########################################
# Elasticsearch metrics export
########################################
{{- if .Values.elasticsearch.metrics.enabled }}
- name: ONTRACK_EXTENSION_ELASTIC_METRICS_ENABLED
  value: "true"
- name: ONTRACK_EXTENSION_ELASTIC_METRICS_INDEX_NAME
  value: {{ .Values.elasticsearch.metrics.index | quote }}
- name: SPRING_ELASTICSEARCH_URIS
  value: {{ required "elasticsearch.uris is required when elasticsearch.metrics.enabled is true" .Values.elasticsearch.uris | quote }}
{{- with .Values.elasticsearch.username }}
- name: SPRING_ELASTICSEARCH_USERNAME
  value: {{ . | quote }}
{{- end }}
{{- with .Values.elasticsearch.existingSecret }}
- name: SPRING_ELASTICSEARCH_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ . | quote }}
      key: {{ $.Values.elasticsearch.existingSecretPasswordKey | quote }}
{{- end }}
{{- end }}
########################################
# Audit trail storage
########################################
{{- $storage := include "ontrack.auditTrail.storage" . | fromJson }}
{{- if $storage.endpoint }}
- name: ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ENDPOINT
  value: {{ $storage.endpoint | quote }}
- name: ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_BUCKET
  value: {{ required "auditTrail.storage.bucket is required when auditTrail.storage.endpoint is set" $storage.bucket | quote }}
- name: ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_REGION
  value: {{ $storage.region | quote }}
- name: ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_PATHSTYLE
  value: {{ $storage.pathStyle | quote }}
{{- with $storage.maxSize }}
- name: ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_MAXSIZE
  value: {{ . | quote }}
{{- end }}
{{- $secret := required "auditTrail.storage.existingSecret is required when auditTrail.storage.endpoint is set: the credentials are only read from a secret" $storage.secret }}
- name: ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_ACCESSKEY
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $storage.accessKeyKey | quote }}
- name: ONTRACK_EXTENSION_AUDITTRAIL_STORAGE_SECRETKEY
  valueFrom:
    secretKeyRef:
      name: {{ $secret | quote }}
      key: {{ $storage.secretKeyKey | quote }}
{{- end }}
########################################
# RabbitMQ configuration
########################################
{{- if .Values.rabbitmq.local }}
- name: SPRING_RABBITMQ_HOST
  value: {{ include "ontrack.rabbitmq.fullname" . | quote }}
{{- if not (has "SPRING_RABBITMQ_USERNAME" $userEnv) }}
- name: SPRING_RABBITMQ_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ include "ontrack.rabbitmq.fullname" . | quote }}
      key: username
{{- end }}
{{- if not (has "SPRING_RABBITMQ_PASSWORD" $userEnv) }}
- name: SPRING_RABBITMQ_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "ontrack.rabbitmq.fullname" . | quote }}
      key: password
{{- end }}
{{- else }}
{{- $external := .Values.rabbitmq.external }}
- name: SPRING_RABBITMQ_HOST
  value: {{ required "rabbitmq.external.host is required when rabbitmq.local is false" $external.host | quote }}
- name: SPRING_RABBITMQ_PORT
  value: {{ $external.port | quote }}
- name: SPRING_RABBITMQ_VIRTUAL_HOST
  value: {{ $external.virtualHost | quote }}
- name: SPRING_RABBITMQ_SSL_ENABLED
  value: {{ $external.ssl | quote }}
{{- if not (has "SPRING_RABBITMQ_USERNAME" $userEnv) }}
- name: SPRING_RABBITMQ_USERNAME
  value: {{ .Values.rabbitmq.auth.username | quote }}
{{- end }}
{{- if not (has "SPRING_RABBITMQ_PASSWORD" $userEnv) }}
- name: SPRING_RABBITMQ_PASSWORD
  value: {{ .Values.rabbitmq.auth.password | quote }}
{{- end }}
{{- end }}
########################################
# Authentication
########################################
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_PROVISIONING
  value: {{ .Values.auth.provisioning | quote }}
{{- if .Values.auth.provisioning }}
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_ADMIN_EMAIL
  value: {{ .Values.auth.admin.email | quote }}
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_ADMIN_FULLNAME
  value: {{ .Values.auth.admin.fullName | quote }}
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_ADMIN_GROUPNAME
  value: {{ .Values.auth.admin.groupName | quote }}
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_ADMIN_FORCE
  value: {{ .Values.auth.admin.force | quote }}
{{- end }}
{{- if (eq "oidc" .Values.auth.kind) }}
  {{- if .Values.auth.oidc.trailingSlash }}
- name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_URI
  value: "{{ .Values.auth.oidc.issuer }}/"
  {{- else }}
- name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_URI
  value: "{{ .Values.auth.oidc.issuer }}"
  {{- end }}
{{- end }}
{{- if (eq "keycloak" .Values.auth.kind) }}
{{- if .Values.auth.keycloak.external.enabled }}
- name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_URI
  value: {{ .Values.auth.keycloak.external.url | quote }}
{{- else }}
- name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_URI
  value: "{{ .Values.ontrack.url }}/{{ .Values.auth.keycloak.service.path }}/realms/{{ .Values.auth.keycloak.realm }}"
- name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_JWK_SET_URI
  value: "http://{{ include "ontrack.fullname" . }}-keycloak:{{ .Values.auth.keycloak.service.port }}/{{ .Values.auth.keycloak.service.path }}/realms/{{ .Values.auth.keycloak.realm }}/protocol/openid-connect/certs"
{{- end }}
{{- end }}
# JWT specifics
{{- if .Values.auth.jwt }}
  {{- if .Values.auth.jwt.debug }}
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_JWT_DEBUG
  value: "true"
- name: LOGGING_LEVEL_ORG_SPRINGFRAMEWORK_SECURITY
  value: DEBUG
  {{- end }}
  {{- if .Values.auth.jwt.audience }}
- name: SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_AUDIENCES
  value: {{ .Values.auth.jwt.audience | quote }}
  {{- end }}
  {{- if .Values.auth.jwt.typ }}
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_JWT_TYP
  value: {{ .Values.auth.jwt.typ | quote }}
  {{- end }}
  {{- if .Values.auth.jwt.claims }}
    {{- if .Values.auth.jwt.claims.email }}
- name: ONTRACK_CONFIG_SECURITY_AUTHORIZATION_JWT_CLAIMS_EMAIL
  value: {{ .Values.auth.jwt.claims.email | quote }}
    {{- end }}
  {{- end }}
{{- end }}
########################################
# Metrics tags
########################################
{{- range $k,$v := .Values.ontrack.management.metrics.tags }}
- name: MANAGEMENT_METRICS_TAGS_{{ $k | snakecase | upper }}
  value: {{ $v | quote }}
{{- end }}
########################################
# Casc
########################################
{{- if .Values.ontrack.casc.enabled }}
- name: ONTRACK_CONFIG_CASC_ENABLED
  value: "true"
{{- $locations := list -}}
{{- if .Values.ontrack.casc.map -}}
  {{- $locations = append $locations (printf "file://%s/map" .Values.ontrack.casc.directory) -}}
{{- end -}}
{{- if .Values.ontrack.casc.secret -}}
  {{- $locations = append $locations (printf "file://%s/secret" .Values.ontrack.casc.directory) -}}
{{- end -}}
{{- if include "ontrack.casc.values" . -}}
  {{- $locations = append $locations (printf "file://%s/values" .Values.ontrack.casc.directory) -}}
{{- end -}}
{{- $locationsValue := join "," $locations }}
{{- if $locationsValue }}
- name: ONTRACK_CONFIG_CASC_LOCATIONS
  value: {{ $locationsValue | quote }}
{{- end }}
{{- if .Values.ontrack.casc.reloading.enabled }}
- name: ONTRACK_CONFIG_CASC_RELOADING_ENABLED
  value: "true"
- name: ONTRACK_CONFIG_CASC_RELOADING_CRON
  value: {{ .Values.ontrack.casc.reloading.cron | quote }}
{{- end }}
- name: ONTRACK_CONFIG_CASC_UPLOAD_ENABLED
  value: {{ .Values.ontrack.casc.upload.enabled | quote }}
{{- end }}
- name: ONTRACK_CONFIG_CASC_SECRETS_TYPE
  value: {{ .Values.ontrack.casc.secrets.mapping | quote }}
- name: ONTRACK_CONFIG_CASC_SECRETS_DIRECTORY
  value: {{ .Values.ontrack.casc.secrets.directory | quote }}
########################################
# License management
########################################
{{- $license := .Values.ontrack.config.license }}
{{- if and (not $license.key) (not $license.existingSecret) }}
{{- fail "A license key is required: set ontrack.config.license.key or ontrack.config.license.existingSecret. A free personal key can be requested at https://yontrack.com/free." }}
{{- end }}
- name: ONTRACK_CONFIG_LICENSE_KEY
{{- if $license.existingSecret }}
  valueFrom:
    secretKeyRef:
      name: {{ $license.existingSecret | quote }}
      key: {{ $license.existingSecretKey | quote }}
{{- else }}
  value: {{ $license.key | quote }}
{{- end }}
########################################
# Kubernetes post-processing of auto-versioning
########################################
{{- $k8s := .Values.autoVersioning.kubernetes }}
- name: ONTRACK_EXTENSION_KUBERNETES_ENABLED
  value: {{ $k8s.enabled | default false | quote }}
{{- if $k8s.enabled }}
{{- with $k8s.namespace }}
- name: ONTRACK_EXTENSION_KUBERNETES_NAMESPACE
  value: {{ . | quote }}
{{- end }}
{{- /* Values left to null are not rendered, so that the defaults of Yontrack apply */}}
{{- $job := $k8s.job }}
{{- $scalars := list
    (list "HARNESS_IMAGE" $k8s.harness.image)
    (list "GIT_USERNAME" $k8s.git.userName)
    (list "GIT_USEREMAIL" $k8s.git.userEmail)
    (list "JOB_TIMEOUT" $job.timeout)
    (list "JOB_MAXTIMEOUT" $job.maxTimeout)
    (list "JOB_TTL" $job.ttl)
    (list "JOB_POLLINTERVAL" $job.pollInterval)
    (list "JOB_LOGTAILLINES" $job.logTailLines)
    (list "JOB_RUNASUSER" $job.runAsUser)
    (list "JOB_RUNASGROUP" $job.runAsGroup)
    (list "JOB_FSGROUP" $job.fsGroup)
    (list "JOB_RESOURCES_REQUESTS_CPU" $job.resources.requests.cpu)
    (list "JOB_RESOURCES_REQUESTS_MEMORY" $job.resources.requests.memory)
    (list "JOB_RESOURCES_LIMITS_CPU" $job.resources.limits.cpu)
    (list "JOB_RESOURCES_LIMITS_MEMORY" $job.resources.limits.memory)
}}
{{- range $scalars }}
{{- if not (kindIs "invalid" (index . 1)) }}
- name: ONTRACK_EXTENSION_KUBERNETES_{{ index . 0 }}
  value: {{ index . 1 | toString | quote }}
{{- end }}
{{- end }}
{{- $lists := list
    (list "ALLOWED_IMAGES" $k8s.allowed.images)
    (list "ALLOWED_SECRETS" $k8s.allowed.secrets)
    (list "JOB_IMAGEPULLSECRETS" $job.imagePullSecrets)
}}
{{- range $lists }}
{{- if index . 1 }}
- name: ONTRACK_EXTENSION_KUBERNETES_{{ index . 0 }}
  value: {{ join "," (index . 1) | quote }}
{{- end }}
{{- end }}
{{- end }}
########################################
# Arbitrary environment variables
########################################
{{- with .Values.ontrack.env }}
{{- . | toYaml | trim | nindent 0 }}
{{- end }}
##############################################
# Arbitrary environment variables (as a map
##############################################
{{- range $key, $value := .Values.ontrack.envMap }}
- name: {{ $key }}
  value: {{ $value | quote }}
{{- end }}
{{- end }}

{{/*
Environment sources of the Yontrack backend container, shared by the Deployment and the contract migrations Job
*/}}
{{- define "ontrack.backend.envFrom" -}}
{{- range .Values.ontrack.extraConfig.secrets }}
- secretRef:
    name: {{ . }}
{{- end }}
{{- range .Values.ontrack.extraConfig.configmaps }}
- configMapRef:
    name: {{ . }}
{{- end }}
{{- end }}

{{/*
Volumes of the Yontrack backend pod, except its data volume, shared by the Deployment and the contract migrations Job
*/}}
{{- define "ontrack.backend.configVolumes" -}}
{{- if eq .Values.ontrack.config.key_store "secret" }}
- name: ontrack-key-store
  secret:
    secretName: {{ .Values.ontrack.config.secret_key_store.secret_name | quote }}
    optional: false
{{- end }}
{{- if and .Values.ontrack.casc.enabled .Values.ontrack.casc.map }}
- name: casc
  configMap:
    name: {{ .Values.ontrack.casc.map | quote }}
    optional: false
{{- end }}
{{- if and .Values.ontrack.casc.enabled .Values.ontrack.casc.secret }}
- name: casc-secret
  secret:
    secretName: {{ .Values.ontrack.casc.secret | quote }}
    optional: false
{{- end }}
{{- if and .Values.ontrack.casc.enabled (include "ontrack.casc.values" .) }}
- name: casc-values
  configMap:
    name: {{ include "ontrack.fullname" . }}-casc
    optional: false
{{- end }}
{{- range .Values.ontrack.casc.secrets.names }}
- name: {{ . | quote }}
  secret:
    secretName: {{ . | quote }}
    optional: false
{{- end }}
{{- if .Values.ontrack.application_yaml }}
- name: application-yaml
  configMap:
    name: {{ include "ontrack.fullname" . }}-application
    optional: false
{{- end }}
{{- end }}
