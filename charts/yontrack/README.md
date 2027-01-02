# yontrack-chart

![Version: 6.7.1](https://img.shields.io/badge/Version-6.7.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 6.0.10](https://img.shields.io/badge/AppVersion-6.0.10-informational?style=flat-square)

A Helm chart for Kubernetes

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` | Node affinity for the Yontrack resources |
| auditTrail.minio.bucket | string | `"yontrack-audit-trail"` | Name of the bucket to create |
| auditTrail.minio.enabled | bool | `false` | Deploying a MinIO-compatible storage for the evidence |
| auditTrail.minio.existingSecret | string | `""` | Name of an existing secret holding the root user & password. When empty, they are generated. |
| auditTrail.minio.image.pullPolicy | string | `"IfNotPresent"` | Pull policy |
| auditTrail.minio.image.repository | string | `"pgsty/silo"` | Image of the MinIO-compatible server (Silo, the community fork of MinIO, which no longer publishes images) |
| auditTrail.minio.image.tag | string | `"RELEASE.2026-09-16T00-00-00Z"` | Version of the image |
| auditTrail.minio.persistence.accessMode | string | `"ReadWriteOnce"` | Access mode of the volume |
| auditTrail.minio.persistence.annotations | object | `{}` | Annotations of the PVC |
| auditTrail.minio.persistence.size | string | `"10Gi"` | Size of the volume |
| auditTrail.minio.persistence.storageClass | string | `""` | Storage class of the volume ("-" for none, empty for the default one) |
| auditTrail.minio.resources | object | `{}` | Resources of the MinIO container |
| auditTrail.minio.rootPasswordKey | string | `"rootPassword"` | Key of the root password in the secret |
| auditTrail.minio.rootUserKey | string | `"rootUser"` | Key of the root user in the secret |
| auditTrail.storage.accessKeyKey | string | `"accessKey"` | Key of the access key in the secret |
| auditTrail.storage.bucket | string | `""` | Name of the bucket, which must exist |
| auditTrail.storage.endpoint | string | `""` | S3 endpoint, like https://s3.<region>.amazonaws.com or https://<region>.digitaloceanspaces.com |
| auditTrail.storage.existingSecret | string | `""` | Name of an existing secret holding the access & secret keys |
| auditTrail.storage.maxSize | string | `""` | Maximum size of an evidence file, like 50MB. When empty, Yontrack's default applies (50MB). |
| auditTrail.storage.pathStyle | bool | `false` | Path-style access to the bucket (true for MinIO) |
| auditTrail.storage.region | string | `"us-east-1"` | Region of the bucket |
| auditTrail.storage.secretKeyKey | string | `"secretKey"` | Key of the secret key in the secret |
| auth | object | `{"admin":{"email":"admin@ontrack.local","force":false,"fullName":"Administrator","groupName":"Administrators"},"keycloak":{"account":{"url":"http://localhost:8008/realms/ontrack/account"},"bootstrap":{"bootstrapSecret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/bootstrap","usernameKey":"username"}},"generate":true,"passwordKey":"password","secretName":"ontrack-keycloak-bootstrap","usernameKey":"username"},"password":"admin","username":"admin"},"client":{"id":"yontrack-client","secret":"yontrack-client-secret"},"clientName":"yontrack-client","external":{"enabled":false,"url":"https://keycloak"},"image":"quay.io/keycloak/keycloak","ldap":{"bindCredential":"admin","bindCredentialSecret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/ldap"}},"secretName":"ontrack-ldap-credentials"},"bindDn":"cn=admin,dc=example,dc=com","components":{},"enabled":false,"groups":{"groupNameLdapAttribute":"cn","groupObjectClasses":"groupOfNames","groupsDn":"ou=groups,dc=example,dc=com","memberofLdapAttribute":"memberOf","membershipAttributeType":"DN","membershipLdapAttribute":"member","membershipUserLdapAttribute":"uid"},"id":"ldap-users","mappers":{"groups":{"preserveGroupInheritance":true},"name":{"attribute":"name","enabled":true}},"name":"ldap-users","rdnLDAPAttribute":"uid","searchScope":1,"testing":{"admin":{"password":"admin"},"enabled":false,"image":"osixia/openldap","provisioning":{"admin":{"sshaPassword":"{SSHA}cqhYu0IJNPgwklQuoENm6PtzGJLpPkgt"},"domain":{"extension":"com","name":"yontrack"},"enabled":true,"organisation":"Yontrack"},"resources":{},"tag":"1.5.0"},"url":"ldap://ldap:389","userObjectClasses":["inetOrgPerson"],"usernameLDAPAttribute":"uid","usersDn":"ou=users,dc=example,dc=com","uuidLDAPAttribute":"entryUUID","vendor":"other"},"logLevel":"INFO","name":"Yontrack","persistence":{"connection":{"database":"keycloak","password":"keycloak","secret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/postgres"}},"name":"keycloak-postgresql"},"username":"keycloak"},"image":{"pullPolicy":"IfNotPresent","repository":"postgres","tag":"17.12-bookworm"},"pvc":{"accessMode":"ReadWriteOnce","annotations":{},"size":"5Gi","storageClass":null},"resources":{},"service":{"type":"ClusterIP"}},"realm":"ontrack","replicas":1,"resources":{},"secret":{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"key":"client-secret","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/client"}},"generate":true,"name":"ontrack-keycloak"},"service":{"annotations":{},"ingressEnabled":true,"path":"keycloak","port":8080},"settings":{"accessTokenLifespan":3600,"admin":{"email":"","enabled":true,"firstName":"Admin","lastName":"User","password":"admin","secret":{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/admin","usernameKey":"username"}},"name":"yontrack-admin"},"username":"admin"},"enabled":true,"groups":[],"registrationAllowed":true,"resetPasswordAllowed":true,"ssoSessionIdleTimeout":3600,"users":[]},"tag":"26.2.5","verbose":false},"kind":"keycloak","next":{"secret":{"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/next-auth"}},"generate":true,"name":"ontrack-next-auth"}},"oidc":{"credentials":{"client":{"clientId":"<client id>","clientSecret":"<client secret>"},"secret":{"enabled":true,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/oidc"}},"secretName":"ontrack-oidc"}},"federatedSignOut":true,"issuer":"","name":"OIDC","scope":"openid profile email","trailingSlash":false},"provisioning":true}` | Authentication |
| auth.admin | object | `{"email":"admin@ontrack.local","force":false,"fullName":"Administrator","groupName":"Administrators"}` | Configuration of the initial administrator |
| auth.admin.email | string | `"admin@ontrack.local"` | Their email |
| auth.admin.force | bool | `false` | Force the creation/update of the administrator user even if it already exists |
| auth.admin.fullName | string | `"Administrator"` | Their full name (if not provided) |
| auth.admin.groupName | string | `"Administrators"` | Group of administrators |
| auth.keycloak | object | `{"account":{"url":"http://localhost:8008/realms/ontrack/account"},"bootstrap":{"bootstrapSecret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/bootstrap","usernameKey":"username"}},"generate":true,"passwordKey":"password","secretName":"ontrack-keycloak-bootstrap","usernameKey":"username"},"password":"admin","username":"admin"},"client":{"id":"yontrack-client","secret":"yontrack-client-secret"},"clientName":"yontrack-client","external":{"enabled":false,"url":"https://keycloak"},"image":"quay.io/keycloak/keycloak","ldap":{"bindCredential":"admin","bindCredentialSecret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/ldap"}},"secretName":"ontrack-ldap-credentials"},"bindDn":"cn=admin,dc=example,dc=com","components":{},"enabled":false,"groups":{"groupNameLdapAttribute":"cn","groupObjectClasses":"groupOfNames","groupsDn":"ou=groups,dc=example,dc=com","memberofLdapAttribute":"memberOf","membershipAttributeType":"DN","membershipLdapAttribute":"member","membershipUserLdapAttribute":"uid"},"id":"ldap-users","mappers":{"groups":{"preserveGroupInheritance":true},"name":{"attribute":"name","enabled":true}},"name":"ldap-users","rdnLDAPAttribute":"uid","searchScope":1,"testing":{"admin":{"password":"admin"},"enabled":false,"image":"osixia/openldap","provisioning":{"admin":{"sshaPassword":"{SSHA}cqhYu0IJNPgwklQuoENm6PtzGJLpPkgt"},"domain":{"extension":"com","name":"yontrack"},"enabled":true,"organisation":"Yontrack"},"resources":{},"tag":"1.5.0"},"url":"ldap://ldap:389","userObjectClasses":["inetOrgPerson"],"usernameLDAPAttribute":"uid","usersDn":"ou=users,dc=example,dc=com","uuidLDAPAttribute":"entryUUID","vendor":"other"},"logLevel":"INFO","name":"Yontrack","persistence":{"connection":{"database":"keycloak","password":"keycloak","secret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/postgres"}},"name":"keycloak-postgresql"},"username":"keycloak"},"image":{"pullPolicy":"IfNotPresent","repository":"postgres","tag":"17.12-bookworm"},"pvc":{"accessMode":"ReadWriteOnce","annotations":{},"size":"5Gi","storageClass":null},"resources":{},"service":{"type":"ClusterIP"}},"realm":"ontrack","replicas":1,"resources":{},"secret":{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"key":"client-secret","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/client"}},"generate":true,"name":"ontrack-keycloak"},"service":{"annotations":{},"ingressEnabled":true,"path":"keycloak","port":8080},"settings":{"accessTokenLifespan":3600,"admin":{"email":"","enabled":true,"firstName":"Admin","lastName":"User","password":"admin","secret":{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/admin","usernameKey":"username"}},"name":"yontrack-admin"},"username":"admin"},"enabled":true,"groups":[],"registrationAllowed":true,"resetPasswordAllowed":true,"ssoSessionIdleTimeout":3600,"users":[]},"tag":"26.2.5","verbose":false}` | Configuration of the local Keycloak instance |
| auth.keycloak.account | object | `{"url":"http://localhost:8008/realms/ontrack/account"}` | Account management from Yontrack |
| auth.keycloak.account.url | string | `"http://localhost:8008/realms/ontrack/account"` | If set to not blank, URL to allow users to manage their own account |
| auth.keycloak.bootstrap | object | `{"bootstrapSecret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/bootstrap","usernameKey":"username"}},"generate":true,"passwordKey":"password","secretName":"ontrack-keycloak-bootstrap","usernameKey":"username"},"password":"admin","username":"admin"}` | Admin user for the admin console of Keycloak |
| auth.keycloak.bootstrap.bootstrapSecret | object | `{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/bootstrap","usernameKey":"username"}},"generate":true,"passwordKey":"password","secretName":"ontrack-keycloak-bootstrap","usernameKey":"username"}` | Secret for the bootstrapping |
| auth.keycloak.bootstrap.bootstrapSecret.enabled | bool | `false` | Enabling using a secret |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret | object | `{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/bootstrap","usernameKey":"username"}}` | Using an external secret |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.enabled | bool | `false` | Creating the external secret definition |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.refreshInterval | string | `"6h"` | Refresh interval |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.store | object | `{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/bootstrap","usernameKey":"username"}` | Location of the secret to bind to |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.store.name | string | `"vault-backend"` | Name of the secret store |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.store.passwordKey | string | `"password"` | Password key |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.store.path | string | `"ontrack/keycloak/bootstrap"` | Path to the secret in the store. The entry is expected to have the following keys: bindDn & bindCredential |
| auth.keycloak.bootstrap.bootstrapSecret.externalSecret.store.usernameKey | string | `"username"` | Username key |
| auth.keycloak.bootstrap.bootstrapSecret.generate | bool | `true` | Generating the secret (the password only, keeping the username) |
| auth.keycloak.bootstrap.bootstrapSecret.passwordKey | string | `"password"` | Secret key for the password |
| auth.keycloak.bootstrap.bootstrapSecret.secretName | string | `"ontrack-keycloak-bootstrap"` | Secret name |
| auth.keycloak.bootstrap.bootstrapSecret.usernameKey | string | `"username"` | Secret key for the username |
| auth.keycloak.bootstrap.password | string | `"admin"` | Password to connect to Bootstrap. Prefer using a secret. |
| auth.keycloak.bootstrap.username | string | `"admin"` | Username to connect to Bootstrap. Prefer using a secret. |
| auth.keycloak.client | object | `{"id":"yontrack-client","secret":"yontrack-client-secret"}` | Connection parameters to Keycloak |
| auth.keycloak.client.id | string | `"yontrack-client"` | Client ID |
| auth.keycloak.client.secret | string | `"yontrack-client-secret"` | Value of the client secret - should not be used in production |
| auth.keycloak.clientName | string | `"yontrack-client"` | Name of the Keycloak client |
| auth.keycloak.external | object | `{"enabled":false,"url":"https://keycloak"}` | If using an external Keycloak instance |
| auth.keycloak.external.enabled | bool | `false` | Enabling an external Keycloak instance |
| auth.keycloak.external.url | string | `"https://keycloak"` | URL to the external Keycloak instance |
| auth.keycloak.image | string | `"quay.io/keycloak/keycloak"` | Image of Keycloak to deploy |
| auth.keycloak.ldap | object | `{"bindCredential":"admin","bindCredentialSecret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/ldap"}},"secretName":"ontrack-ldap-credentials"},"bindDn":"cn=admin,dc=example,dc=com","components":{},"enabled":false,"groups":{"groupNameLdapAttribute":"cn","groupObjectClasses":"groupOfNames","groupsDn":"ou=groups,dc=example,dc=com","memberofLdapAttribute":"memberOf","membershipAttributeType":"DN","membershipLdapAttribute":"member","membershipUserLdapAttribute":"uid"},"id":"ldap-users","mappers":{"groups":{"preserveGroupInheritance":true},"name":{"attribute":"name","enabled":true}},"name":"ldap-users","rdnLDAPAttribute":"uid","searchScope":1,"testing":{"admin":{"password":"admin"},"enabled":false,"image":"osixia/openldap","provisioning":{"admin":{"sshaPassword":"{SSHA}cqhYu0IJNPgwklQuoENm6PtzGJLpPkgt"},"domain":{"extension":"com","name":"yontrack"},"enabled":true,"organisation":"Yontrack"},"resources":{},"tag":"1.5.0"},"url":"ldap://ldap:389","userObjectClasses":["inetOrgPerson"],"usernameLDAPAttribute":"uid","usersDn":"ou=users,dc=example,dc=com","uuidLDAPAttribute":"entryUUID","vendor":"other"}` | Configuration of Keycloak to use a LDAP for user federation |
| auth.keycloak.ldap.bindCredential | string | `"admin"` | Bind credentials Not recommended in production, better use a secret |
| auth.keycloak.ldap.bindCredentialSecret | object | `{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/ldap"}},"secretName":"ontrack-ldap-credentials"}` | Bind credentials in a secret |
| auth.keycloak.ldap.bindCredentialSecret.enabled | bool | `false` | Using a secret to store the credentials |
| auth.keycloak.ldap.bindCredentialSecret.externalSecret | object | `{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/ldap"}}` | Using an external secret |
| auth.keycloak.ldap.bindCredentialSecret.externalSecret.enabled | bool | `false` | Creating the external secret definition |
| auth.keycloak.ldap.bindCredentialSecret.externalSecret.refreshInterval | string | `"6h"` | Refresh interval |
| auth.keycloak.ldap.bindCredentialSecret.externalSecret.store | object | `{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/ldap"}` | Location of the secret to bind to |
| auth.keycloak.ldap.bindCredentialSecret.externalSecret.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| auth.keycloak.ldap.bindCredentialSecret.externalSecret.store.name | string | `"vault-backend"` | Name of the secret store |
| auth.keycloak.ldap.bindCredentialSecret.externalSecret.store.path | string | `"ontrack/keycloak/ldap"` | Path to the secret in the store. The entry is expected to have the following keys: bindDn & bindCredential |
| auth.keycloak.ldap.bindCredentialSecret.secretName | string | `"ontrack-ldap-credentials"` | Name of the secret This secret is expected to have the following keys: * bindDn * bindCredential |
| auth.keycloak.ldap.bindDn | string | `"cn=admin,dc=example,dc=com"` | Bind DN Prefer using a secret |
| auth.keycloak.ldap.components | object | `{}` | If defined, provides the _whole_ LDAP configuration in Keycloak (under the `components` node) |
| auth.keycloak.ldap.enabled | bool | `false` | Using a LDAP |
| auth.keycloak.ldap.groups | object | `{"groupNameLdapAttribute":"cn","groupObjectClasses":"groupOfNames","groupsDn":"ou=groups,dc=example,dc=com","memberofLdapAttribute":"memberOf","membershipAttributeType":"DN","membershipLdapAttribute":"member","membershipUserLdapAttribute":"uid"}` | Configuration of the LDAP groups |
| auth.keycloak.ldap.groups.groupsDn | string | `"ou=groups,dc=example,dc=com"` | Groups DN |
| auth.keycloak.ldap.id | string | `"ldap-users"` | ID of the LDAP federation in Keycloak |
| auth.keycloak.ldap.mappers | object | `{"groups":{"preserveGroupInheritance":true},"name":{"attribute":"name","enabled":true}}` | Mappers configurations |
| auth.keycloak.ldap.mappers.groups | object | `{"preserveGroupInheritance":true}` | `groups` mapper |
| auth.keycloak.ldap.mappers.groups.preserveGroupInheritance | bool | `true` | Preserve group inheritance |
| auth.keycloak.ldap.mappers.name | object | `{"attribute":"name","enabled":true}` | Mapping of the full name |
| auth.keycloak.ldap.mappers.name.attribute | string | `"name"` | LDAP attribute containing the full name |
| auth.keycloak.ldap.mappers.name.enabled | bool | `true` | Enabling the mapper |
| auth.keycloak.ldap.name | string | `"ldap-users"` | Name of the LDAP federation in Keycloak |
| auth.keycloak.ldap.rdnLDAPAttribute | string | `"uid"` | LDAP attributes: DN |
| auth.keycloak.ldap.searchScope | int | `1` | Search scope for the users 1: One Level 2: Subtree |
| auth.keycloak.ldap.testing | object | `{"admin":{"password":"admin"},"enabled":false,"image":"osixia/openldap","provisioning":{"admin":{"sshaPassword":"{SSHA}cqhYu0IJNPgwklQuoENm6PtzGJLpPkgt"},"domain":{"extension":"com","name":"yontrack"},"enabled":true,"organisation":"Yontrack"},"resources":{},"tag":"1.5.0"}` | Creating a testing LDAP instance |
| auth.keycloak.ldap.testing.admin | object | `{"password":"admin"}` | Admin user |
| auth.keycloak.ldap.testing.admin.password | string | `"admin"` | Its password |
| auth.keycloak.ldap.testing.enabled | bool | `false` | Enabling the creation of the LDAP test instance |
| auth.keycloak.ldap.testing.image | string | `"osixia/openldap"` | Image to be used for the LDAP service |
| auth.keycloak.ldap.testing.provisioning | object | `{"admin":{"sshaPassword":"{SSHA}cqhYu0IJNPgwklQuoENm6PtzGJLpPkgt"},"domain":{"extension":"com","name":"yontrack"},"enabled":true,"organisation":"Yontrack"}` | Provisioning of the LDAP |
| auth.keycloak.ldap.testing.provisioning.admin | object | `{"sshaPassword":"{SSHA}cqhYu0IJNPgwklQuoENm6PtzGJLpPkgt"}` | Admin user |
| auth.keycloak.ldap.testing.provisioning.admin.sshaPassword | string | `"{SSHA}cqhYu0IJNPgwklQuoENm6PtzGJLpPkgt"` | SSHA admin password `slappasswd -h {SSHA} -s admin` |
| auth.keycloak.ldap.testing.provisioning.domain | object | `{"extension":"com","name":"yontrack"}` | Domain name |
| auth.keycloak.ldap.testing.provisioning.enabled | bool | `true` | Is it enabled? |
| auth.keycloak.ldap.testing.provisioning.organisation | string | `"Yontrack"` | Organization name |
| auth.keycloak.ldap.testing.resources | object | `{}` | Resources to allocate |
| auth.keycloak.ldap.testing.tag | string | `"1.5.0"` | Tag to be used for the LDAP service |
| auth.keycloak.ldap.url | string | `"ldap://ldap:389"` | URL to the ldap |
| auth.keycloak.ldap.userObjectClasses | list | `["inetOrgPerson"]` | LDAP attributes: class for the user object |
| auth.keycloak.ldap.usernameLDAPAttribute | string | `"uid"` | LDAP attributes: username |
| auth.keycloak.ldap.usersDn | string | `"ou=users,dc=example,dc=com"` | Users DN |
| auth.keycloak.ldap.uuidLDAPAttribute | string | `"entryUUID"` | LDAP attributes: unique ID |
| auth.keycloak.ldap.vendor | string | `"other"` | Vendor name |
| auth.keycloak.logLevel | string | `"INFO"` | Log level for the local Keycloak instance |
| auth.keycloak.name | string | `"Yontrack"` | Name to use on the Signin page |
| auth.keycloak.persistence | object | `{"connection":{"database":"keycloak","password":"keycloak","secret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/postgres"}},"name":"keycloak-postgresql"},"username":"keycloak"},"image":{"pullPolicy":"IfNotPresent","repository":"postgres","tag":"17.12-bookworm"},"pvc":{"accessMode":"ReadWriteOnce","annotations":{},"size":"5Gi","storageClass":null},"resources":{},"service":{"type":"ClusterIP"}}` | Persistence options for Keycloak |
| auth.keycloak.persistence.connection | object | `{"database":"keycloak","password":"keycloak","secret":{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/postgres"}},"name":"keycloak-postgresql"},"username":"keycloak"}` | Connection parameters |
| auth.keycloak.persistence.connection.database | string | `"keycloak"` | Database name |
| auth.keycloak.persistence.connection.password | string | `"keycloak"` | Password |
| auth.keycloak.persistence.connection.secret | object | `{"enabled":false,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/postgres"}},"name":"keycloak-postgresql"}` | Credentials stored in a secret |
| auth.keycloak.persistence.connection.secret.enabled | bool | `false` | Using the secret for the credentials |
| auth.keycloak.persistence.connection.secret.externalSecret | object | `{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/postgres"}}` | Using an external secret |
| auth.keycloak.persistence.connection.secret.externalSecret.enabled | bool | `false` | Creating the external secret definition |
| auth.keycloak.persistence.connection.secret.externalSecret.refreshInterval | string | `"6h"` | Refresh interval |
| auth.keycloak.persistence.connection.secret.externalSecret.store | object | `{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/postgres"}` | Location of the secret to bind to |
| auth.keycloak.persistence.connection.secret.externalSecret.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| auth.keycloak.persistence.connection.secret.externalSecret.store.name | string | `"vault-backend"` | Name of the secret store |
| auth.keycloak.persistence.connection.secret.externalSecret.store.path | string | `"ontrack/keycloak/postgres"` | The entry is expected to have the following keys: username & password |
| auth.keycloak.persistence.connection.secret.name | string | `"keycloak-postgresql"` | The secret is expected to have the following keys: username & password |
| auth.keycloak.persistence.connection.username | string | `"keycloak"` | Username |
| auth.keycloak.persistence.image | object | `{"pullPolicy":"IfNotPresent","repository":"postgres","tag":"17.12-bookworm"}` | Image for Postgres, the same as the bundled one (`postgresql.image`) |
| auth.keycloak.persistence.image.pullPolicy | string | `"IfNotPresent"` | Pull policy |
| auth.keycloak.persistence.image.repository | string | `"postgres"` | Image repository |
| auth.keycloak.persistence.image.tag | string | `"17.12-bookworm"` | Image tag |
| auth.keycloak.persistence.pvc | object | `{"accessMode":"ReadWriteOnce","annotations":{},"size":"5Gi","storageClass":null}` | PVC setup |
| auth.keycloak.persistence.pvc.accessMode | string | `"ReadWriteOnce"` | PVC access mode |
| auth.keycloak.persistence.pvc.annotations | object | `{}` | Annotations for the PVC |
| auth.keycloak.persistence.pvc.size | string | `"5Gi"` | Disk size |
| auth.keycloak.persistence.pvc.storageClass | string | `nil` | If defined, storageClassName: <storageClass> If set to "-", storageClassName: "", which disables dynamic provisioning If undefined (the default) or set to null, no storageClassName spec is   set, choosing the default provisioner.  (gp2 on AWS, standard on   GKE, AWS & OpenStack) |
| auth.keycloak.persistence.resources | object | `{}` | Resources to allocate to Postgres |
| auth.keycloak.persistence.service | object | `{"type":"ClusterIP"}` | Postgres service |
| auth.keycloak.persistence.service.type | string | `"ClusterIP"` | Service type |
| auth.keycloak.realm | string | `"ontrack"` | Name of the realm to create in Keycloak to serve the Yontrack users |
| auth.keycloak.replicas | int | `1` | Number of replicas for the local Keycloak instance. See "Keycloak replicas" in the README before raising it. |
| auth.keycloak.resources | object | `{}` | Resources to allocate to the local Keycloak instance |
| auth.keycloak.secret | object | `{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"key":"client-secret","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/client"}},"generate":true,"name":"ontrack-keycloak"}` | Connection parameters to Keycloak stored in a secret |
| auth.keycloak.secret.enabled | bool | `false` | Using a secret to store the client secret |
| auth.keycloak.secret.external | object | `{"enabled":false,"refreshInterval":"6h","store":{"key":"client-secret","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/client"}}` | External secret for the client secret |
| auth.keycloak.secret.external.enabled | bool | `false` | Creating the external secret definition |
| auth.keycloak.secret.external.refreshInterval | string | `"6h"` | Refresh interval |
| auth.keycloak.secret.external.store | object | `{"key":"client-secret","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/keycloak/client"}` | Location of the secret to bind to |
| auth.keycloak.secret.external.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| auth.keycloak.secret.external.store.name | string | `"vault-backend"` | Name of the secret store |
| auth.keycloak.secret.external.store.path | string | `"ontrack/keycloak/client"` | Path to the secret in the store. |
| auth.keycloak.secret.generate | bool | `true` | Generating the client secret |
| auth.keycloak.secret.name | string | `"ontrack-keycloak"` | Name of the secret to use |
| auth.keycloak.service | object | `{"annotations":{},"ingressEnabled":true,"path":"keycloak","port":8080}` | Service setup for the local Keycloak instance |
| auth.keycloak.service.annotations | object | `{}` | Annotations for the Keycloak Service only, merged over `service.annotations` (these ones win on a same key) |
| auth.keycloak.service.ingressEnabled | bool | `true` | Enabling Keycloak in the Ingress |
| auth.keycloak.service.path | string | `"keycloak"` | Relative path for the local Keycloak instance (relatively to the Yontrack main URL) |
| auth.keycloak.service.port | int | `8080` | Port of the service for the local Keycloak instance |
| auth.keycloak.settings | object | `{"accessTokenLifespan":3600,"admin":{"email":"","enabled":true,"firstName":"Admin","lastName":"User","password":"admin","secret":{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/admin","usernameKey":"username"}},"name":"yontrack-admin"},"username":"admin"},"enabled":true,"groups":[],"registrationAllowed":true,"resetPasswordAllowed":true,"ssoSessionIdleTimeout":3600,"users":[]}` | Provisioning settings |
| auth.keycloak.settings.accessTokenLifespan | int | `3600` | Access Token Lifespan (in seconds) |
| auth.keycloak.settings.admin | object | `{"email":"","enabled":true,"firstName":"Admin","lastName":"User","password":"admin","secret":{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/admin","usernameKey":"username"}},"name":"yontrack-admin"},"username":"admin"}` | Initial Yontrack user to create |
| auth.keycloak.settings.admin.email | string | `""` | Email If not set, `auth.admin.email` is used |
| auth.keycloak.settings.admin.enabled | bool | `true` | Enabling the provisioning of the admin user |
| auth.keycloak.settings.admin.firstName | string | `"Admin"` | First name |
| auth.keycloak.settings.admin.lastName | string | `"User"` | Last name |
| auth.keycloak.settings.admin.password | string | `"admin"` | Password (would need to be changed) |
| auth.keycloak.settings.admin.secret | object | `{"enabled":false,"external":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/admin","usernameKey":"username"}},"name":"yontrack-admin"}` | Fetching the admin user from a secret |
| auth.keycloak.settings.admin.secret.enabled | bool | `false` | Using a secret to store the admin credentials (username & password keys) |
| auth.keycloak.settings.admin.secret.external | object | `{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/admin","usernameKey":"username"}}` | External secret for the admin credentials |
| auth.keycloak.settings.admin.secret.external.enabled | bool | `false` | Creating the external secret definition |
| auth.keycloak.settings.admin.secret.external.refreshInterval | string | `"6h"` | Refresh interval |
| auth.keycloak.settings.admin.secret.external.store | object | `{"kind":"ClusterSecretStore","name":"vault-backend","passwordKey":"password","path":"ontrack/keycloak/admin","usernameKey":"username"}` | Location of the secret to bind to |
| auth.keycloak.settings.admin.secret.external.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| auth.keycloak.settings.admin.secret.external.store.name | string | `"vault-backend"` | Name of the secret store |
| auth.keycloak.settings.admin.secret.external.store.path | string | `"ontrack/keycloak/admin"` | Path to the secret in the store. |
| auth.keycloak.settings.admin.secret.name | string | `"yontrack-admin"` | Name of the secret to use |
| auth.keycloak.settings.admin.username | string | `"admin"` | Username |
| auth.keycloak.settings.enabled | bool | `true` | Provisioning of Keycloak is enabled |
| auth.keycloak.settings.groups | list | `[]` | Names of the groups to create in the realm, carried in the `groups` claim. Not compatible with `auth.keycloak.ldap`. See `users` for existing installations. |
| auth.keycloak.settings.registrationAllowed | bool | `true` | Enabling users to register in the local instance of Keycloak |
| auth.keycloak.settings.resetPasswordAllowed | bool | `true` | Enabling users to reset their passwords |
| auth.keycloak.settings.ssoSessionIdleTimeout | int | `3600` | SSO idle time (in seconds) |
| auth.keycloak.settings.users | list | `[]` | Users to create in the realm, next to the `admin` user. Not compatible with `auth.keycloak.ldap`. Each user needs a `username`, an `email`, a `firstName`, a `lastName`, the `groups` it belongs to (declared in `groups`) and a `passwordSecret` (`name` & `key` of an existing secret containing its password, which must not contain `"` nor `\`). Passwords are never in the values nor in the rendered realm. On an existing installation, a post-install/post-upgrade job adds the missing groups & users to the realm: existing groups & users are left untouched (their passwords & groups are not updated). |
| auth.keycloak.tag | string | `"26.2.5"` | Version this image of Keycloak to deploy |
| auth.keycloak.verbose | bool | `false` | Starting the server in verbose mode |
| auth.kind | string | `"keycloak"` | Type of authentication |
| auth.next | object | `{"secret":{"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/next-auth"}},"generate":true,"name":"ontrack-next-auth"}}` | Unique secret used by Next Auth in Yontrack to create session cookies |
| auth.next.secret | object | `{"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/next-auth"}},"generate":true,"name":"ontrack-next-auth"}` | Secret definition |
| auth.next.secret.externalSecret | object | `{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/next-auth"}}` | Using an external secret |
| auth.next.secret.externalSecret.enabled | bool | `false` | Creating the external secret definition |
| auth.next.secret.externalSecret.refreshInterval | string | `"6h"` | Refresh interval |
| auth.next.secret.externalSecret.store | object | `{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/next-auth"}` | Location of the secret to bind to |
| auth.next.secret.externalSecret.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| auth.next.secret.externalSecret.store.name | string | `"vault-backend"` | Name of the secret store |
| auth.next.secret.externalSecret.store.path | string | `"ontrack/next-auth"` | The entry is expected to have the following keys: username & password |
| auth.next.secret.generate | bool | `true` | Generating the secret |
| auth.next.secret.name | string | `"ontrack-next-auth"` | Name of the secret The secret must have an `secret` entry |
| auth.oidc | object | `{"credentials":{"client":{"clientId":"<client id>","clientSecret":"<client secret>"},"secret":{"enabled":true,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/oidc"}},"secretName":"ontrack-oidc"}},"federatedSignOut":true,"issuer":"","name":"OIDC","scope":"openid profile email","trailingSlash":false}` | OIDC configuration (disabled by default) |
| auth.oidc.credentials | object | `{"client":{"clientId":"<client id>","clientSecret":"<client secret>"},"secret":{"enabled":true,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/oidc"}},"secretName":"ontrack-oidc"}}` | Credentials used to contact the OIDC provider |
| auth.oidc.credentials.client | object | `{"clientId":"<client id>","clientSecret":"<client secret>"}` | ... or provided directly in the values (ok for testing) If a secret (or external secret) is provided, these values are not used |
| auth.oidc.credentials.client.clientId | string | `"<client id>"` | OIDC Client ID |
| auth.oidc.credentials.client.clientSecret | string | `"<client secret>"` | OIDC Client Secret |
| auth.oidc.credentials.secret | object | `{"enabled":true,"externalSecret":{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/oidc"}},"secretName":"ontrack-oidc"}` | Either stored in a secret (recommended) |
| auth.oidc.credentials.secret.enabled | bool | `true` | Enabling the secret |
| auth.oidc.credentials.secret.externalSecret | object | `{"enabled":false,"refreshInterval":"6h","store":{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/oidc"}}` | Depending on your setup, you can also just create an external secret definition, pointing to the actual secret in a secret provided like Vault or your cloud secret manager If not using an external secret, Yontrack expects you to create the secret manually. |
| auth.oidc.credentials.secret.externalSecret.enabled | bool | `false` | Enabling the creation of the external secret |
| auth.oidc.credentials.secret.externalSecret.refreshInterval | string | `"6h"` | Refresh interval |
| auth.oidc.credentials.secret.externalSecret.store | object | `{"kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/oidc"}` | Location of the secret to bind to |
| auth.oidc.credentials.secret.externalSecret.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| auth.oidc.credentials.secret.externalSecret.store.name | string | `"vault-backend"` | Name of the secret store |
| auth.oidc.credentials.secret.externalSecret.store.path | string | `"ontrack/oidc"` | Path to the secret in the store. The entry is expected to have the following keys: clientId & clientSecret |
| auth.oidc.credentials.secret.secretName | string | `"ontrack-oidc"` | The secret is expected to have the following keys: clientId & clientSecret |
| auth.oidc.federatedSignOut | bool | `true` | Signing out of Yontrack also signs the user out at the provider (`NEXTAUTH_FEDERATED_SIGNOUT`). This requires `<ontrack.url>/api/auth/signout-complete` to be registered at the provider as a post-logout redirect URI. Set to `false` to sign users out of Yontrack only, for example to keep a provider session shared with other applications. |
| auth.oidc.issuer | string | `""` | OIDC issuer URL |
| auth.oidc.name | string | `"OIDC"` | Display name for your IdP (used for the login page) |
| auth.oidc.scope | string | `"openid profile email"` | OIDC scope |
| auth.oidc.trailingSlash | bool | `false` | Trailing slash for the issuer URL (used for Auth0) |
| auth.provisioning | bool | `true` | Provisioning of groups & initial administrator |
| autoVersioning.kubernetes.allowed.images | list | `[]` | Patterns of the images that the post-processing may run, `*` matching any characters (empty: none is allowed) |
| autoVersioning.kubernetes.allowed.secrets | list | `[]` | Names of the Secrets, in the namespace of the Jobs, that the post-processing may expose to the images (empty: none is allowed) |
| autoVersioning.kubernetes.enabled | bool | `false` | Enabling the post-processing. It mounts the token of the service account in the Yontrack backend pod. |
| autoVersioning.kubernetes.git.userEmail | string | `nil` | Email of the author of the commits (Yontrack's default: `no-reply@yontrack.invalid`) |
| autoVersioning.kubernetes.git.userName | string | `nil` | Name of the author of the commits (Yontrack's default: `Yontrack`) |
| autoVersioning.kubernetes.harness.image | string | `nil` | Image running the clone & push steps of the Jobs, providing `sh` and `git` and running as a non-root user (Yontrack's default: `alpine/git:v2.49.1`) |
| autoVersioning.kubernetes.job.fsGroup | int | `nil` | File system group of the Job pods (Yontrack's default: `1000`) |
| autoVersioning.kubernetes.job.imagePullSecrets | list | `[]` | Names of the Secrets, in the namespace of the Jobs, used to pull the images |
| autoVersioning.kubernetes.job.logTailLines | int | `nil` | Number of lines of the logs of a Job kept in the auto-versioning audit (Yontrack's default: `100`) |
| autoVersioning.kubernetes.job.maxTimeout | string | `nil` | Maximum timeout of a Job, kept under 1h because of the lifetime of the GitHub App tokens (Yontrack's default: `30m`) |
| autoVersioning.kubernetes.job.pollInterval | string | `nil` | Interval between two checks of a Job (Yontrack's default: `5s`) |
| autoVersioning.kubernetes.job.resources.limits.cpu | string | `nil` | CPU limit (Yontrack's default: `1`) |
| autoVersioning.kubernetes.job.resources.limits.memory | string | `nil` | Memory limit (Yontrack's default: `1Gi`) |
| autoVersioning.kubernetes.job.resources.requests.cpu | string | `nil` | CPU request (Yontrack's default: `100m`) |
| autoVersioning.kubernetes.job.resources.requests.memory | string | `nil` | Memory request (Yontrack's default: `256Mi`) |
| autoVersioning.kubernetes.job.runAsGroup | int | `nil` | Group of the Job pods (Yontrack's default: `1000`) |
| autoVersioning.kubernetes.job.runAsUser | int | `nil` | User of the Job pods, never 0 (Yontrack's default: `1000`) |
| autoVersioning.kubernetes.job.timeout | string | `nil` | Default timeout of a Job (Yontrack's default: `10m`) |
| autoVersioning.kubernetes.job.ttl | string | `nil` | Time a finished Job is kept (Yontrack's default: `1h`) |
| autoVersioning.kubernetes.namespace | string | `""` | Namespace of the Jobs and their Secrets, which must exist. Empty for the namespace of the release. A dedicated namespace, holding only the allowed Secrets, is recommended. |
| autoVersioning.kubernetes.networkPolicy.egress | list | `[]` | Egress rules (`NetworkPolicyEgressRule` list) replacing the default ones (DNS, TCP 443 & 22) |
| autoVersioning.kubernetes.networkPolicy.enabled | bool | `false` | Rendering a NetworkPolicy for the Job pods, in their namespace: no ingress, and egress limited to DNS and to the TCP ports 443 & 22 |
| autoVersioning.kubernetes.rbac.create | bool | `true` | Creating a `Role` and a `RoleBinding` in the namespace of the Jobs for the service account of the chart |
| elasticsearch.existingSecret | string | `""` | Name of an existing secret holding the password to connect to Elasticsearch |
| elasticsearch.existingSecretPasswordKey | string | `"password"` | Key of the password in the existing secret |
| elasticsearch.metrics.enabled | bool | `false` | Enabling the export of the metrics to Elasticsearch |
| elasticsearch.metrics.index | string | `"ontrack_metrics"` | Name of the Elasticsearch index for the metrics |
| elasticsearch.uris | string | `""` | URIs of the Elasticsearch cluster (comma-separated), required when the metrics export is enabled |
| elasticsearch.username | string | `""` | Username to connect to Elasticsearch |
| emptyDir | object | `{}` | In case you want to specify different resources for emptyDir than {} |
| extraContainers | list | `[]` | Array of extra containers to run alongside the Yontrack container  Example: - name: myapp-container   image: busybox   command: ['sh', '-c', 'echo Hello && sleep 3600']  |
| fullnameOverride | string | `""` | If defined, uses this name for the resource names instead of the using the chart name |
| global | object | `{"compatibility":{"openshift":{"adaptSecurityContext":"auto"}}}` | Global configuration |
| global.compatibility | object | `{"openshift":{"adaptSecurityContext":"auto"}}` | Configuration for OpenShift |
| global.compatibility.openshift.adaptSecurityContext | string | `"auto"` | Whether to adapt the security context for OpenShift: with `openshift.enabled`, `auto` or `force` leave the security contexts of the pods to OpenShift |
| image.pullPolicy | string | `"IfNotPresent"` | Pull policy |
| image.repository | string | `"yontrack/yontrack"` | Image to use for Yontrack (backend) |
| image.tag | string | `""` | Overrides the image tag whose default is the chart appVersion. |
| imagePullSecrets | list | `[]` | List of secrets used to pull images |
| includeVersionLabels | bool | `false` | When false (default), omits `helm.sh/chart` and `app.kubernetes.io/version` from all resource labels. Enable when you want standard Kubernetes recommended labels for observability/filtering. Keeping this false avoids noisy diffs in GitOps rendered-manifest workflows. |
| ingress.annotations | object | `{}` | Annotations for the Ingress |
| ingress.enabled | bool | `true` | Creating an Ingress for the Yontrack different services. This is required when using Keycloak. |
| ingress.host | string | `"ontrack.local"` | Host for Yontrack |
| ingress.ingressClassName | string | `""` | Ingress class name |
| ingress.tls.enabled | bool | `true` | Using TLS for Yontrack |
| ingress.tls.secretName | string | `""` | Name of the secret containing the TLS certificate If not provided, defaults to <host>-tls |
| ingress.uploads.annotations | object | `{}` | Annotations of the upload Ingress, overriding the default ones: `nginx.ingress.kubernetes.io/proxy-body-size` (auditTrail.storage.maxSize plus 1 MB) and `nginx.ingress.kubernetes.io/proxy-request-buffering: "off"` |
| ingress.uploads.enabled | bool | `true` | Rendering the evidence upload paths in a dedicated Ingress (same class, host, TLS & annotations as the main one, except the cert-manager ones). When disabled, the main Ingress serves them with its own body size limit. |
| initContainers | object | `{"image":{"repository":"busybox","tag":"1.38.0"},"resources":{"limits":{"cpu":"100m","memory":"50Mi"},"requests":{"cpu":"100m","memory":"50Mi"}}}` | General configuration of the init containers |
| initContainers.image | object | `{"repository":"busybox","tag":"1.38.0"}` | Configuration of the image used for the init containers |
| initContainers.image.repository | string | `"busybox"` | Image repository (including the registry) |
| initContainers.resources | object | `{"limits":{"cpu":"100m","memory":"50Mi"},"requests":{"cpu":"100m","memory":"50Mi"}}` | Resources for the init containers of Yontrack |
| initContainers.resources.limits.cpu | string | `"100m"` | CPU limits for the init containers |
| initContainers.resources.limits.memory | string | `"50Mi"` | Memory limits for the init containers |
| initContainers.resources.requests.cpu | string | `"100m"` | CPU request for the init containers |
| initContainers.resources.requests.memory | string | `"50Mi"` | Memory request for the init containers |
| management.service.annotations | object | `{}` | Annotations for the management service. Only used when specific == true |
| management.service.port | int | `8800` | Exposed port for the Yontrack management service. Must be different from `service.port`. |
| management.service.specific | bool | `false` | Set to true to have the management port exposed by another Service. By default, using the same service and two different named ports. Required to use a `service.type` other than ClusterIP, since the management port must never be exposed outside the cluster. |
| management.service.type | string | `"ClusterIP"` | Service type for the management. Only used when specific == true. Must be ClusterIP: the management port must never be exposed outside the cluster. |
| nameOverride | string | `""` | Name to use instead of the chart name |
| networkPolicy.enabled | bool | `false` | Rendering a NetworkPolicy for the bundled Postgres and one for the bundled RabbitMQ: they then only accept connections on their port (5432, 5672), from the pods of the namespace and from `networkPolicy.from` |
| networkPolicy.from | list | `[]` | Other sources allowed to connect to the bundled Postgres & RabbitMQ (`NetworkPolicyPeer` list), for example `namespaceSelector`s |
| nodeSelector | object | `{}` | Node selectors for the Yontrack resources |
| ontrack.ai.anthropic.apiKey.existingSecret | string | `""` | Name of the existing Secret holding the API key |
| ontrack.ai.anthropic.apiKey.existingSecretKey | string | `"api-key"` | Key of the API key in the Secret |
| ontrack.ai.anthropic.apiKey.external | object | `{"enabled":false,"refreshInterval":"6h","store":{"key":"api-key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/ai"}}` | Using an external secret to create the `existingSecret` Secret |
| ontrack.ai.anthropic.apiKey.external.enabled | bool | `false` | Activate the creation of the External secret (`existingSecret` is then required, as its target) |
| ontrack.ai.anthropic.apiKey.external.refreshInterval | string | `"6h"` | Refresh interval |
| ontrack.ai.anthropic.apiKey.external.store | object | `{"key":"api-key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/ai"}` | Location of the secret to bind to |
| ontrack.ai.anthropic.apiKey.external.store.key | string | `"api-key"` | Name of the property holding the API key in the store |
| ontrack.ai.anthropic.apiKey.external.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| ontrack.ai.anthropic.apiKey.external.store.name | string | `"vault-backend"` | Name of the secret store |
| ontrack.ai.anthropic.apiKey.external.store.path | string | `"ontrack/ai"` | Path to the secret in the store |
| ontrack.ai.anthropic.baseUrl | string | `""` | Base URL of the API. When empty: `https://api.anthropic.com` for the Anthropic API; for Foundry, set either this (the `/anthropic` endpoint of the resource) or `foundry.resource`. |
| ontrack.ai.anthropic.foundry.authentication | string | `"API_KEY"` | `API_KEY` (the key of `anthropic.apiKey`) or `ENTRA_ID` (a token from Microsoft Entra ID) |
| ontrack.ai.anthropic.foundry.entraId.authorityHost | string | `""` | Authority host, for the sovereign clouds. Left to the backend default (`https://login.microsoftonline.com`) when empty. |
| ontrack.ai.anthropic.foundry.entraId.clientId | string | `""` | Client ID of the application, or of the workload identity (required) |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret | string | `""` | Name of the existing Secret holding the client secret |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecretKey | string | `"client-secret"` | Key of the client secret in the Secret |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external | object | `{"enabled":false,"refreshInterval":"6h","store":{"key":"client-secret","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/ai"}}` | Using an external secret to create the `existingSecret` Secret |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external.enabled | bool | `false` | Activate the creation of the External secret (`existingSecret` is then required, as its target) |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external.refreshInterval | string | `"6h"` | Refresh interval |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external.store | object | `{"key":"client-secret","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/ai"}` | Location of the secret to bind to |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external.store.key | string | `"client-secret"` | Name of the property holding the client secret in the store |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external.store.name | string | `"vault-backend"` | Name of the secret store |
| ontrack.ai.anthropic.foundry.entraId.clientSecret.external.store.path | string | `"ontrack/ai"` | Path to the secret in the store |
| ontrack.ai.anthropic.foundry.entraId.tenantId | string | `""` | ID of the Entra ID tenant (required) |
| ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled | bool | `false` | Uses the workload identity: adds the `azure.workload.identity/use: "true"` label to the backend pod, and reads the federated token file the AKS webhook mounts |
| ontrack.ai.anthropic.foundry.entraId.workloadIdentity.federatedTokenFile | string | `"/var/run/secrets/azure/tokens/azure-identity-token"` | Path of the federated token file (the `AZURE_FEDERATED_TOKEN_FILE` of the AKS webhook) |
| ontrack.ai.anthropic.foundry.resource | string | `""` | Name of the Foundry resource, giving `https://<resource>.services.ai.azure.com/anthropic`. Exactly one of `resource` and `anthropic.baseUrl` must be set. The models are the names of the deployments. |
| ontrack.ai.anthropic.maxTokens | string | `nil` | Maximum number of tokens of one reply. Left to the backend default (4096) when null. |
| ontrack.ai.anthropic.variant | string | `"ANTHROPIC"` | `ANTHROPIC` for the Anthropic API, `FOUNDRY` for Claude on Microsoft Foundry |
| ontrack.ai.bedrock.endpoint | string | `""` | Endpoint of the Bedrock runtime, instead of the one of the region (a VPC endpoint, for example) |
| ontrack.ai.bedrock.maxTokens | string | `nil` | Maximum number of tokens of one reply. Left to the backend default (4096) when null. |
| ontrack.ai.bedrock.region | string | `""` | AWS region of Bedrock, for example `eu-west-1` (required) |
| ontrack.ai.caps.dailyTokenBudget | string | `nil` | Daily budget of tokens of each user, renewed at midnight UTC (backend default: 2000000) |
| ontrack.ai.caps.maxMessageLength | string | `nil` | Maximum length, in characters, of a message of a user (backend default: 4000) |
| ontrack.ai.caps.maxReplyLength | string | `nil` | Maximum length, in characters, of the text of a reply of the model (backend default: 4000) |
| ontrack.ai.caps.maxTokensPerTurn | string | `nil` | Maximum number of tokens, input and output, in one turn (backend default: 500000) |
| ontrack.ai.caps.maxToolCallsPerTurn | string | `nil` | Maximum number of tool calls in one turn (backend default: 25) |
| ontrack.ai.caps.maxTurnsPerSession | string | `nil` | Maximum number of turns of one session (backend default: 50) |
| ontrack.ai.caps.toolResultMaxSize | string | `nil` | Maximum size, in characters, of the result of one tool call (backend default: 20000) |
| ontrack.ai.defaultModel | string | `""` | Model used when the user does not choose one. Must be one of `models`; required when `models` lists several. |
| ontrack.ai.enabled | bool | `false` | Enables the AI assistant. When `false` (the default), nothing about the assistant is rendered. |
| ontrack.ai.maxRetries | string | `nil` | Retries of a failed call to the model. Left to the backend default (2) when null. |
| ontrack.ai.models | list | `[]` | Models a user may choose from. Required when enabled. |
| ontrack.ai.openaiCompatible.apiKey.existingSecret | string | `""` | Name of the existing Secret holding the API key |
| ontrack.ai.openaiCompatible.apiKey.existingSecretKey | string | `"api-key"` | Key of the API key in the Secret |
| ontrack.ai.openaiCompatible.apiKey.external | object | `{"enabled":false,"refreshInterval":"6h","store":{"key":"api-key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/ai"}}` | Using an external secret to create the `existingSecret` Secret |
| ontrack.ai.openaiCompatible.apiKey.external.enabled | bool | `false` | Activate the creation of the External secret (`existingSecret` is then required, as its target) |
| ontrack.ai.openaiCompatible.apiKey.external.refreshInterval | string | `"6h"` | Refresh interval |
| ontrack.ai.openaiCompatible.apiKey.external.store | object | `{"key":"api-key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/ai"}` | Location of the secret to bind to |
| ontrack.ai.openaiCompatible.apiKey.external.store.key | string | `"api-key"` | Name of the property holding the API key in the store |
| ontrack.ai.openaiCompatible.apiKey.external.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| ontrack.ai.openaiCompatible.apiKey.external.store.name | string | `"vault-backend"` | Name of the secret store |
| ontrack.ai.openaiCompatible.apiKey.external.store.path | string | `"ontrack/ai"` | Path to the secret in the store |
| ontrack.ai.openaiCompatible.baseUrl | string | `""` | Base URL of the Chat Completions API, for example `https://api.openai.com/v1` (required) |
| ontrack.ai.provider | string | `""` | Kind of the model provider: `anthropic` (the Anthropic API, or Claude on Microsoft Foundry), `bedrock` (Amazon Bedrock) or `openai-compatible` (any Chat Completions API). Required when enabled. |
| ontrack.ai.sessionRetention | string | `nil` | Inactive sessions are deleted after this number of days. Left to the backend default (30) when null. |
| ontrack.ai.timeout | string | `nil` | Timeout of one call to the model, in seconds. Left to the backend default (120) when null. |
| ontrack.ai.turnTimeout | string | `nil` | A turn waiting this number of minutes with no replica processing it is ended. Left to the backend default (10) when null. |
| ontrack.application_yaml | string | `""` | Application configuration file as a YAML content |
| ontrack.casc | object | `{"directory":"/var/ontrack/casc","enabled":true,"externalSecrets":{"enabled":false,"refreshInterval":"6h","secretKeys":[],"secretName":"ontrack-casc-secrets","store":{"kind":"ClusterSecretStore","name":"vault-backend"}},"map":"","mapValues":{"mapEntryName":"casc.yaml"},"reloading":{"cron":"","enabled":false},"secret":"","secrets":{"directory":"/var/ontrack/casc/mapping","mapping":"env","names":[]},"upload":{"enabled":false}}` | CasC configuration |
| ontrack.casc.directory | string | `"/var/ontrack/casc"` | Path where to mount the Casc files |
| ontrack.casc.enabled | bool | `true` | Is Casc enabled? |
| ontrack.casc.externalSecrets | object | `{"enabled":false,"refreshInterval":"6h","secretKeys":[],"secretName":"ontrack-casc-secrets","store":{"kind":"ClusterSecretStore","name":"vault-backend"}}` | List of external secrets to declare |
| ontrack.casc.externalSecrets.enabled | bool | `false` | Enabling the creation of the external secret |
| ontrack.casc.externalSecrets.refreshInterval | string | `"6h"` | Refresh interval |
| ontrack.casc.externalSecrets.secretKeys | list | `[]` | List of secret keys to create |
| ontrack.casc.externalSecrets.secretName | string | `"ontrack-casc-secrets"` | Name of the secret to create |
| ontrack.casc.externalSecrets.store | object | `{"kind":"ClusterSecretStore","name":"vault-backend"}` | Location of the secret to bind to |
| ontrack.casc.externalSecrets.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| ontrack.casc.externalSecrets.store.name | string | `"vault-backend"` | Name of the secret store |
| ontrack.casc.map | string | `""` | Config map containing all Casc files |
| ontrack.casc.mapValues | object | `{"mapEntryName":"casc.yaml"}` | Casc from values |
| ontrack.casc.mapValues.mapEntryName | string | `"casc.yaml"` | Name of the entry to hold the values |
| ontrack.casc.reloading | object | `{"cron":"","enabled":false}` | Auto reload configuration |
| ontrack.casc.reloading.cron | string | `""` | Auto reload cron schedule Leave empty to be a manual job only |
| ontrack.casc.reloading.enabled | bool | `false` | Auto reload activation |
| ontrack.casc.secret | string | `""` | Secret map containing all secret Casc files |
| ontrack.casc.secrets | object | `{"directory":"/var/ontrack/casc/mapping","mapping":"env","names":[]}` | Mapping of secrets |
| ontrack.casc.secrets.directory | string | `"/var/ontrack/casc/mapping"` | Directory where to map the secrets (for mapping = env) |
| ontrack.casc.secrets.mapping | string | `"env"` | Secret mapping mode |
| ontrack.casc.secrets.names | list | `[]` | List of secret names to mount |
| ontrack.casc.upload | object | `{"enabled":false}` | Uploading the Casc |
| ontrack.casc.upload.enabled | bool | `false` | Casc upload activation |
| ontrack.config.key_store | string | `"jdbc"` | Using the database to store the key by default |
| ontrack.config.license.existingSecret | string | `""` | Name of an existing Secret holding the license key. When set, it is used instead of `key`. |
| ontrack.config.license.existingSecretKey | string | `"key"` | Key of the license key in the existing Secret |
| ontrack.config.license.external | object | `{"enabled":false,"refreshInterval":"6h","store":{"key":"key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/license"}}` | Using an external secret to create the `existingSecret` Secret |
| ontrack.config.license.external.enabled | bool | `false` | Activate the creation of the External secret (`existingSecret` is then required, as its target) |
| ontrack.config.license.external.refreshInterval | string | `"6h"` | Refresh interval |
| ontrack.config.license.external.store | object | `{"key":"key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/license"}` | Location of the secret to bind to |
| ontrack.config.license.external.store.key | string | `"key"` | Name of the property holding the license key in the store |
| ontrack.config.license.external.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| ontrack.config.license.external.store.name | string | `"vault-backend"` | Name of the secret store |
| ontrack.config.license.external.store.path | string | `"ontrack/license"` | Path to the secret in the store |
| ontrack.config.license.key | string | `""` | License key (required, unless `existingSecret` is set). A free personal key can be requested at https://yontrack.com/free. |
| ontrack.config.secret_key_store.directory | string | `"/var/ontrack/key_store"` | Directory to use inside the container |
| ontrack.config.secret_key_store.external | object | `{"auditTrail":{"decodingStrategy":"None","key":"","path":""},"enabled":false,"refreshInterval":"6h","store":{"key":"key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/encryption"}}` | Using an external secret |
| ontrack.config.secret_key_store.external.auditTrail | object | `{"decodingStrategy":"None","key":"","path":""}` | Ed25519 instance key of the audit trail, provisioned as `audit-trail.ed25519` in the key store |
| ontrack.config.secret_key_store.external.auditTrail.decodingStrategy | string | `"None"` | Decoding of the property: `None` for a PEM, `Base64` for a base64-encoded PEM or DER |
| ontrack.config.secret_key_store.external.auditTrail.key | string | `""` | Property of the store entry holding the Ed25519 instance key of the audit trail (PKCS#8, PEM). When empty, the key is not mapped and the instance runs unendorsed. |
| ontrack.config.secret_key_store.external.auditTrail.path | string | `""` | Path of the store entry holding the instance key, when it differs from `store.path` |
| ontrack.config.secret_key_store.external.enabled | bool | `false` | Activate the creation of the External secret |
| ontrack.config.secret_key_store.external.refreshInterval | string | `"6h"` | Refresh interval |
| ontrack.config.secret_key_store.external.store | object | `{"key":"key","kind":"ClusterSecretStore","name":"vault-backend","path":"ontrack/encryption"}` | Location of the secret to bind to |
| ontrack.config.secret_key_store.external.store.key | string | `"key"` | Name of the key in the external secret |
| ontrack.config.secret_key_store.external.store.kind | string | `"ClusterSecretStore"` | Scope of the secret store |
| ontrack.config.secret_key_store.external.store.name | string | `"vault-backend"` | Name of the secret store |
| ontrack.config.secret_key_store.external.store.path | string | `"ontrack/encryption"` | Path to the secret in the store. |
| ontrack.config.secret_key_store.secret_name | string | `"ontrack-key-store"` | Name of the secret |
| ontrack.contractMigrations.activeDeadlineSeconds | int | `600` | Maximum duration of the contract migrations Job, in seconds (`activeDeadlineSeconds`). It is failed past it. |
| ontrack.database.poolSize | int | `30` | Maximum size of the main connection pool of each backend (`SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE`), also used by the contract migrations Job. With the bundled database, it is counted in the connection budget checked against `postgresql.maxConnections` (see "Database connections" in the chart README). |
| ontrack.env | list | `[]` | Arbitrary environment variables, using https://kubernetes.io/docs/reference/generated/kubernetes-api/v1.35/#envvar-v1-core. The chart does not write `SPRING_DATASOURCE_HIKARI_MAXIMUMPOOLSIZE`, `SPRING_RABBITMQ_USERNAME` and `SPRING_RABBITMQ_PASSWORD` when they are set here or in `ontrack.envMap`, for example to read the RabbitMQ credentials from a secret with `valueFrom`. |
| ontrack.envMap | object | `{}` | Arbitrary environment variables (as a map). Like in `ontrack.env`, they replace the pool size and the RabbitMQ credentials written by the chart. |
| ontrack.extraConfig.configmaps | list | `[]` | Arbitrary config map sources |
| ontrack.extraConfig.secrets | list | `[]` | Arbitrary secrets map sources |
| ontrack.management.metrics.tags.application | string | `"ontrack"` | Application tag to add to all exposed metrics |
| ontrack.mcp.allowedOrigins | list | `[]` | Origins, besides the UI URL (`ontrack.url`), from which an MCP client running in a browser may call the server, as `https://host[:port]`. A request without an `Origin` header (claude.ai, Claude Code, Cursor) is always accepted. |
| ontrack.mcp.ceiling | string | `nil` | Ceiling of the write modes of the MCP server: `read-only`, `confirm` or `auto`. When set, it is rendered in the CasC (`ontrack.config.settings.agent-write-modes.mcp`), and resets any change made in the settings at each startup. When null (the default), it is left to the settings of Yontrack, which start at `read-only`. |
| ontrack.mcp.enabled | bool | `false` | Enables the MCP server. When `false` (the default), nothing about the server is rendered. |
| ontrack.mcp.ingress.annotations | object | `{}` | Annotations of the MCP Ingress, overriding the default one: `nginx.ingress.kubernetes.io/proxy-buffering: "off"` |
| ontrack.mcp.ingress.dedicated | bool | `true` | Rendering the MCP paths in a dedicated Ingress (same class, host, TLS & annotations as the main one, except the cert-manager ones), so that their responses are not buffered. When disabled, the main Ingress serves them, with its own annotations. |
| ontrack.mcp.oauth.accessTokenValidity | string | `nil` | Validity of an access token, as a duration (`1h`) |
| ontrack.mcp.oauth.allowedRedirectHosts | list | `[]` | Hosts the redirect URIs of the clients may point at, as `claude.ai` or `localhost` (empty: any host) |
| ontrack.mcp.oauth.cimd.enabled | bool | `nil` | Accepting the clients identified by the URL of their metadata document, which the backend fetches (`true`) |
| ontrack.mcp.oauth.codeValidity | string | `nil` | Validity of an authorization code, single use, as a duration (`60s`) |
| ontrack.mcp.oauth.dcr.enabled | bool | `nil` | Accepting the registration of the clients on `POST /oauth/register` (`true`) |
| ontrack.mcp.oauth.dcr.unusedRetention | string | `nil` | Time after which a registration which never completed an authorization is deleted, as a duration (`24h`) |
| ontrack.mcp.oauth.refreshTokenValidity | string | `nil` | Validity of a refresh token, renewed at each refresh, as a duration (`30d`) |
| ontrack.persistence.accessMode | string | `"ReadWriteOnce"` | PVC access mode |
| ontrack.persistence.annotations | object | `{}` | Set annotations on pvc |
| ontrack.persistence.enabled | bool | `true` | Enabling the persistent storage (ignored when `ontrack.zeroDowntimeUpgrades` is `true`) |
| ontrack.persistence.ephemeral.enabled | bool | `true` | `true`: a generic ephemeral volume (one PVC per pod, deleted with the pod, Kubernetes >= 1.23), sized by `ontrack.persistence.size`, with `ontrack.persistence.storageClass`. `false`: an `emptyDir` limited to `ontrack.persistence.size`, requested as ephemeral storage on the node. |
| ontrack.persistence.size | string | `"5Gi"` | PVC initial size (also the size of the ephemeral data volume when `ontrack.zeroDowntimeUpgrades` is `true`) |
| ontrack.persistence.storageClass | string | `nil` | If defined, storageClassName: <storageClass> If set to "-", storageClassName: "", which disables dynamic provisioning If undefined (the default) or set to null, no storageClassName spec is   set, choosing the default provisioner.  (gp2 on AWS, standard on   GKE, AWS & OpenStack) Also used by the generic ephemeral volume when `ontrack.zeroDowntimeUpgrades` is `true`. |
| ontrack.podAnnotations | object | `{}` | Annotations for the Yontrack pod |
| ontrack.probes | object | `{"liveness":{"failureThreshold":3,"initialDelaySeconds":60,"periodSeconds":60,"timeoutSeconds":5},"readiness":{"failureThreshold":3,"initialDelaySeconds":60,"periodSeconds":60,"timeoutSeconds":5},"startup":{"failureThreshold":36,"initialDelaySeconds":30,"periodSeconds":10,"timeoutSeconds":5}}` | Probes configuration |
| ontrack.probes.liveness | object | `{"failureThreshold":3,"initialDelaySeconds":60,"periodSeconds":60,"timeoutSeconds":5}` | Liveness probe configuration |
| ontrack.probes.liveness.failureThreshold | int | `3` | Failure threshold of the liveness probe |
| ontrack.probes.liveness.initialDelaySeconds | int | `60` | Initial delay of the liveness probe |
| ontrack.probes.liveness.periodSeconds | int | `60` | Liveness probe interval |
| ontrack.probes.liveness.timeoutSeconds | int | `5` | Timeout of each liveness probe |
| ontrack.probes.readiness | object | `{"failureThreshold":3,"initialDelaySeconds":60,"periodSeconds":60,"timeoutSeconds":5}` | Readiness probe configuration |
| ontrack.probes.readiness.failureThreshold | int | `3` | Failure threshold of the readiness probe |
| ontrack.probes.readiness.initialDelaySeconds | int | `60` | Initial delay of the readiness probe |
| ontrack.probes.readiness.periodSeconds | int | `60` | Readiness probe interval |
| ontrack.probes.readiness.timeoutSeconds | int | `5` | Timeout of each readiness probe |
| ontrack.probes.startup | object | `{"failureThreshold":36,"initialDelaySeconds":30,"periodSeconds":10,"timeoutSeconds":5}` | Startup probe configuration. The startup budget is `initialDelaySeconds` + `failureThreshold` × `periodSeconds` (390 s by default): the first start runs all the database migrations. |
| ontrack.probes.startup.failureThreshold | int | `36` | Failure threshold at startup |
| ontrack.probes.startup.initialDelaySeconds | int | `30` | Initial delay at startup |
| ontrack.probes.startup.periodSeconds | int | `10` | Probe interval at startup |
| ontrack.probes.startup.timeoutSeconds | int | `5` | Timeout of each startup probe |
| ontrack.profiles | string | `"prod"` | Comma-separated list of active Spring profiles |
| ontrack.replicas | int | `1` | Number of backend replicas. Above `1`, requires `ontrack.zeroDowntimeUpgrades: true` (the render fails otherwise) and Yontrack 6.0.0-beta.8 or later, and adds a PodDisruptionBudget and a spread of the pods across nodes (`ontrack.topologySpread`). Each replica counts in the connection budget checked against `postgresql.maxConnections`. See "High availability" in the chart README. |
| ontrack.resources.limits.cpu | string | `"800m"` | Yontrack resources |
| ontrack.resources.limits.memory | string | `"2Gi"` | Yontrack resources |
| ontrack.resources.requests.cpu | string | `"800m"` | Yontrack resources |
| ontrack.service.annotations | object | `{}` | Annotations for the Yontrack backend Service only, merged over `service.annotations` (these ones win on a same key). For example, for the health checks of an AWS ALB, whose `/` answers `401` on the backend: `alb.ingress.kubernetes.io/healthcheck-path: /manage/health/readiness` and `alb.ingress.kubernetes.io/healthcheck-port: "8800"`. |
| ontrack.topologySpread.enabled | bool | `true` | Spreading the backend pods (`topologySpreadConstraints`, `maxSkew: 1`) |
| ontrack.topologySpread.minDomains | int | `2` | With `DoNotSchedule` only: below this number of eligible domains, a domain already holding a backend pod cannot take another (`minDomains`), so that one node left (autoscaler scale-down, drain) never takes them all. `0` leaves it out |
| ontrack.topologySpread.topologyKey | string | `"kubernetes.io/hostname"` | Topology domain the pods are spread across |
| ontrack.topologySpread.whenUnsatisfiable | string | `"ScheduleAnyway"` | `ScheduleAnyway` (soft: a pod is still scheduled when the spread cannot be kept) or `DoNotSchedule` (hard) |
| ontrack.ui.config | object | `{"customSignin":true}` | UI configuration |
| ontrack.ui.config.customSignin | bool | `true` | Using the custom signin page |
| ontrack.ui.image | string | `"yontrack/yontrack-ui"` | Image to use for the UI |
| ontrack.ui.podAnnotations | object | `{}` | Annotations for the Yontrack UI pod |
| ontrack.ui.replicas | int | `1` | Number of replicas for the UI (experimental, unless `ontrack.zeroDowntimeUpgrades` is `true`). Above `1`, adds a PodDisruptionBudget and a spread of the pods across nodes (`ontrack.ui.topologySpread`). |
| ontrack.ui.resources | object | `{"limits":{"cpu":"800m","memory":"1Gi"},"requests":{"cpu":"800m","memory":"1Gi"}}` | Next UI resources |
| ontrack.ui.resources.limits.cpu | string | `"800m"` | Next UI resources |
| ontrack.ui.resources.limits.memory | string | `"1Gi"` | Next UI resources |
| ontrack.ui.resources.requests.cpu | string | `"800m"` | Next UI resources |
| ontrack.ui.resources.requests.memory | string | `"1Gi"` | Next UI resources |
| ontrack.ui.service.annotations | object | `{}` | Annotations for the UI Service only, merged over `service.annotations` (these ones win on a same key) |
| ontrack.ui.service.port | int | `3000` | Exposed port for the Yontrack IO |
| ontrack.ui.topologySpread.enabled | bool | `true` | Spreading the UI pods (`topologySpreadConstraints`, `maxSkew: 1`) |
| ontrack.ui.topologySpread.minDomains | int | `2` | With `DoNotSchedule` only: below this number of eligible domains, a domain already holding a UI pod cannot take another (`minDomains`), so that one node left (autoscaler scale-down, drain) never takes them all. `0` leaves it out |
| ontrack.ui.topologySpread.topologyKey | string | `"kubernetes.io/hostname"` | Topology domain the pods are spread across |
| ontrack.ui.topologySpread.whenUnsatisfiable | string | `"ScheduleAnyway"` | `ScheduleAnyway` (soft: a pod is still scheduled when the spread cannot be kept) or `DoNotSchedule` (hard) |
| ontrack.url | string | `"http://localhost:3000"` | Yontrack root URL - must point to the UI service |
| ontrack.zeroDowntimeUpgrades | bool | `false` | Upgrade mode. `false` (default): one pod, the data PVC, the pod is restarted on upgrade. `true`: rolling update without downtime, for the backend and the UI. Requires a `jdbc` or `secret` key store (`ontrack.config.key_store`). `ontrack.persistence.enabled` is ignored: the pod gets its own ephemeral data volume, sized by `ontrack.persistence.size` (see `ontrack.persistence.ephemeral.enabled`). The readiness probe runs every 5 s with a failure threshold of 2 (only `ontrack.probes.readiness.timeoutSeconds` is used), the backend and UI pods wait 10 s before stopping, and the backend has 60 s to terminate. The contract migrations (destructive schema changes) are deferred, and run by a post-install/post-upgrade hook Job once the rollout is done: `helm upgrade` needs `--wait`. Under ArgoCD, the backend rolls out first (sync wave 0), then the UI (wave 1), then the hook Job (`PostSync`). |
| openshift | object | `{"enabled":false}` | Configuration for OpenShift |
| openshift.enabled | bool | `false` | Whether to enable OpenShift specific resources (like Routes) |
| podAnnotations | object | `{}` | Annotations for all pods |
| podSecurityContext | object | `{}` | Security context for all pods |
| postgresql.affinity | object | `{}` | Affinity of the bundled database |
| postgresql.auth | object | `{"database":"ontrack","password":"ontrack","username":"ontrack"}` | Credentials of Yontrack and its database. With the bundled Postgres, stored in the `<release>-postgresql` secret, and only used to create the database at the first start: changing them later has no effect on Postgres. |
| postgresql.auth.database | string | `"ontrack"` | Name of the database |
| postgresql.auth.password | string | `"ontrack"` | Password |
| postgresql.auth.username | string | `"ontrack"` | Username |
| postgresql.config | string | `""` | Extra lines of the `postgresql.conf` of the bundled database, after `listen_addresses` and `max_connections` (set `postgresql.maxConnections` instead of `max_connections`). Changing them restarts Postgres. |
| postgresql.image.pullPolicy | string | `"IfNotPresent"` | Pull policy |
| postgresql.image.repository | string | `"postgres"` | Repository of the image |
| postgresql.image.tag | string | `"17.12-bookworm"` | Tag of the image. Postgres 17 on Debian 12, like the Bitnami image of the 5.x charts, so that their data is used as is. |
| postgresql.local | bool | `true` | Deploying the bundled Postgres. When `false`, Yontrack connects to `postgresql.postgresqlUrl`, or to the database set by `postgresql.postgresFromEnv`. |
| postgresql.maxConnections | int | `150` | `max_connections` of the bundled database (`postgresql.local: true`). The render fails when it is below the connection budget of the backends (see "Database connections" in the chart README). Changing it restarts Postgres. |
| postgresql.nodeSelector | object | `{}` | Node selector of the bundled database |
| postgresql.persistence.annotations | object | `{}` | Annotations of the claim |
| postgresql.persistence.size | string | `"8Gi"` | Size of the volume |
| postgresql.persistence.storageClass | string | `""` | Storage class of the volume ("-" for none, empty for the default one) |
| postgresql.postgresFromEnv | bool | `false` | External database (`postgresql.local: false`) set by environment variables (`SPRING_DATASOURCE_*`, for example in `ontrack.extraConfig`) instead of `postgresql.postgresqlUrl` |
| postgresql.postgresqlUrl | string | `""` | JDBC URL of the external database (`postgresql.local: false`), used with `postgresql.auth.username` & `password` |
| postgresql.resources | object | `{"limits":{"cpu":"150m","memory":"192Mi"},"requests":{"cpu":"100m","memory":"128Mi"}}` | Resources of the bundled database |
| postgresql.tolerations | list | `[]` | Tolerations of the bundled database |
| rabbitmq.affinity | object | `{}` | Affinity of the bundled RabbitMQ |
| rabbitmq.auth | object | `{"password":"ontrack","username":"ontrack"}` | Credentials of Yontrack. With the bundled RabbitMQ, stored in the `<release>-rabbitmq` secret, and only used to create the user at the first start: changing them later has no effect on RabbitMQ. Ignored by the backend when `SPRING_RABBITMQ_USERNAME` or `SPRING_RABBITMQ_PASSWORD` is set in `ontrack.env` or `ontrack.envMap` (for example from the secret of an external RabbitMQ). |
| rabbitmq.auth.password | string | `"ontrack"` | Password |
| rabbitmq.auth.username | string | `"ontrack"` | Username |
| rabbitmq.external.host | string | `""` | Host of the external RabbitMQ (required when `rabbitmq.local` is `false`) |
| rabbitmq.external.port | int | `5672` | AMQP port |
| rabbitmq.external.ssl | bool | `false` | Connecting with TLS |
| rabbitmq.external.virtualHost | string | `"/"` | Virtual host |
| rabbitmq.image.pullPolicy | string | `"IfNotPresent"` | Pull policy |
| rabbitmq.image.repository | string | `"rabbitmq"` | Repository of the image. Without the management plugin, which Yontrack does not use: for its UI, use the `-management` variant of the tag, and a port-forward to 15672 (the Services do not expose it). |
| rabbitmq.image.tag | string | `"4.4.2"` | Tag of the image |
| rabbitmq.local | bool | `true` | Deploying the bundled RabbitMQ, a single node. When `false`, Yontrack connects to `rabbitmq.external`. |
| rabbitmq.nodeSelector | object | `{}` | Node selector of the bundled RabbitMQ |
| rabbitmq.persistence.annotations | object | `{}` | Annotations of the claim |
| rabbitmq.persistence.size | string | `"8Gi"` | Size of the volume |
| rabbitmq.persistence.storageClass | string | `""` | Storage class of the volume ("-" for none, empty for the default one) |
| rabbitmq.resources | object | `{"limits":{"cpu":"375m","memory":"384Mi"},"requests":{"cpu":"250m","memory":"256Mi"}}` | Resources of the bundled RabbitMQ |
| rabbitmq.tolerations | list | `[]` | Tolerations of the bundled RabbitMQ |
| securityContext | object | `{}` | Security context for the containers |
| service.annotations | object | `{}` | Annotations for all the Services of Yontrack, the UI, Keycloak, its database and the testing LDAP. See `ontrack.service.annotations`, `ontrack.ui.service.annotations` and `auth.keycloak.service.annotations` for a single Service. |
| service.port | int | `8080` | Exposed port for the Yontrack service |
| service.type | string | `"ClusterIP"` | Service type for the Yontrack service. Must be ClusterIP unless `management.service.specific` is true, since the management port must never be exposed outside the cluster. |
| serviceAccount.annotations | object | `{}` | Annotations to add to the service account |
| serviceAccount.create | bool | `true` | Specifies whether a service account should be created |
| serviceAccount.name | string | `""` | The name of the service account to use. If not set and create is true, a name is generated using the fullname template |
| tolerations | list | `[]` | Node tolerations for the Yontrack resources |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v1.14.2](https://github.com/norwoodj/helm-docs/releases/v1.14.2)
