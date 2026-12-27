{{/*
Environment of the MCP server (`ontrack.config.extension.mcp.*`), for the backend Deployment only: nothing at all when
the server is disabled. The contract migrations Job does not need it. The variables set in ontrack.env or
ontrack.envMap are not written.
*/}}
{{- define "ontrack.mcp.env" -}}
{{- $mcp := .Values.ontrack.mcp }}
{{- if $mcp.enabled }}
{{- /* Checks the ceiling, whose CasC is not rendered at all when the CasC is disabled */}}
{{- $_ := include "ontrack.mcp.ceiling" . }}
{{- $vars := list (list "ENABLED" "true") }}
{{- with $mcp.allowedOrigins }}
{{- $vars = append $vars (list "ALLOWED_ORIGINS" (join "," .)) }}
{{- end }}
{{- $userEnv := include "ontrack.backend.userEnv" . | fromJsonArray }}
{{- range $vars }}
{{- $name := printf "ONTRACK_CONFIG_EXTENSION_MCP_%s" (index . 0) }}
{{- if not (has $name $userEnv) }}
- name: {{ $name }}
  value: {{ index . 1 | quote }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Ingress paths of the MCP server, to the backend: in the MCP Ingress, or in the main one when it is not dedicated
*/}}
{{- define "ontrack.mcp.ingressPaths" -}}
{{- $fullName := include "ontrack.fullname" . -}}
# MCP server
- path: "/mcp"
  pathType: Exact
  backend:
    service:
      name: {{ $fullName }}
      port:
        number: {{ .Values.service.port }}
# OAuth discovery metadata of the MCP server (RFC 9728)
{{- range list "/.well-known/oauth-protected-resource" "/.well-known/oauth-protected-resource/mcp" }}
- path: {{ . | quote }}
  pathType: Exact
  backend:
    service:
      name: {{ $fullName }}
      port:
        number: {{ $.Values.service.port }}
{{- end }}
{{- end }}

{{/*
Ceiling of the write modes of the MCP server, as the name of its constant in Yontrack (READ_ONLY, CONFIRM, AUTO), or
nothing when the server is disabled or the ceiling is left to the settings of Yontrack
*/}}
{{- define "ontrack.mcp.ceiling" -}}
{{- $mcp := .Values.ontrack.mcp }}
{{- if and $mcp.enabled (not (kindIs "invalid" $mcp.ceiling)) }}
{{- $modes := dict "read-only" "READ_ONLY" "confirm" "CONFIRM" "auto" "AUTO" }}
{{- if not (hasKey $modes (toString $mcp.ceiling)) }}
{{- fail (printf "ontrack.mcp.ceiling must be read-only, confirm or auto, not %s." (toString $mcp.ceiling)) }}
{{- end }}
{{- if not .Values.ontrack.casc.enabled }}
{{- fail "ontrack.mcp.ceiling is set through the CasC: it requires ontrack.casc.enabled." }}
{{- end }}
{{- if dig "ontrack" "config" "settings" "agent-write-modes" "" (.Values.casc | default dict) }}
{{- fail "The ceiling of the MCP server is set by both ontrack.mcp.ceiling and casc.ontrack.config.settings.agent-write-modes: keep only one." }}
{{- end }}
{{- get $modes (toString $mcp.ceiling) }}
{{- end }}
{{- end }}

{{/*
CasC of the `casc` value, with the ceiling of the MCP server when it is set, as YAML; nothing when both are empty
*/}}
{{- define "ontrack.casc.values" -}}
{{- $casc := deepCopy (.Values.casc | default dict) }}
{{- with include "ontrack.mcp.ceiling" . }}
{{- $casc = mergeOverwrite $casc (dict "ontrack" (dict "config" (dict "settings" (dict "agent-write-modes" (dict "mcp" .))))) }}
{{- end }}
{{- if $casc }}
{{- toYaml $casc }}
{{- end }}
{{- end }}

{{/*
"true" when the public OIDC client of the MCP clients is created in the realm of the chart's own Keycloak
*/}}
{{- define "ontrack.mcp.keycloakClient" -}}
{{- $mcp := .Values.ontrack.mcp }}
{{- $keycloak := .Values.auth.keycloak }}
{{- and $mcp.enabled $mcp.keycloak.enabled (eq "keycloak" .Values.auth.kind) (not $keycloak.external.enabled) (or $keycloak.settings.enabled $keycloak.ldap.enabled) -}}
{{- end }}

{{/*
Public OIDC client of the MCP clients, as JSON: PKCE (S256), standard flow only, refresh tokens (with offline_access as
an optional scope, which claude.ai asks for), and the same default scopes as the client of the UI (the email claim)
*/}}
{{- define "ontrack.mcp.keycloakClientJson" -}}
{{- $client := .Values.ontrack.mcp.keycloak }}
{{- if not $client.clientId }}
{{- fail "ontrack.mcp.keycloak.clientId is required when ontrack.mcp.keycloak.enabled is true." }}
{{- end }}
{{- if not $client.redirectUris }}
{{- fail "ontrack.mcp.keycloak.redirectUris must not be empty when ontrack.mcp.keycloak.enabled is true." }}
{{- end }}
{{- toJson (dict
    "clientId" $client.clientId
    "name" "Yontrack MCP"
    "description" "MCP clients of Yontrack (claude.ai, Claude Code, Cursor...)"
    "enabled" true
    "protocol" "openid-connect"
    "publicClient" true
    "standardFlowEnabled" true
    "implicitFlowEnabled" false
    "directAccessGrantsEnabled" false
    "serviceAccountsEnabled" false
    "authorizationServicesEnabled" false
    "redirectUris" $client.redirectUris
    "webOrigins" (list "+")
    "attributes" (dict "pkce.code.challenge.method" "S256")
    "defaultClientScopes" (list "web-origins" "acr" "roles" "profile" "groups" "basic" "email")
    "optionalClientScopes" (list "offline_access")) }}
{{- end }}
