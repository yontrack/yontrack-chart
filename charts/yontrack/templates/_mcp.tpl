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
{{- /* Authorization server of the MCP clients (#226): only the settings which are set, Yontrack has the defaults */}}
{{- $oauth := $mcp.oauth | default dict }}
{{- range list (list "ACCESS_TOKEN_VALIDITY" $oauth.accessTokenValidity) (list "REFRESH_TOKEN_VALIDITY" $oauth.refreshTokenValidity) (list "CODE_VALIDITY" $oauth.codeValidity) (list "CIMD_ENABLED" (dig "cimd" "enabled" nil $oauth)) (list "DCR_ENABLED" (dig "dcr" "enabled" nil $oauth)) (list "DCR_UNUSED_RETENTION" (dig "dcr" "unusedRetention" nil $oauth)) }}
{{- if not (kindIs "invalid" (index . 1)) }}
{{- $vars = append $vars (list (printf "OAUTH_%s" (index . 0)) (toString (index . 1))) }}
{{- end }}
{{- end }}
{{- with $oauth.allowedRedirectHosts }}
{{- $vars = append $vars (list "OAUTH_ALLOWED_REDIRECT_HOSTS" (join "," .)) }}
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
# Yontrack as the OAuth authorization server of the MCP clients (#226): its metadata (RFC 8414), the registration of
# the clients (RFC 7591), the tokens and their revocation. The sign-in & consent page, /oauth/authorize, is the UI's.
{{- range list "/.well-known/oauth-authorization-server" "/oauth/register" "/oauth/token" "/oauth/revoke" }}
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
Values of the MCP server removed from the chart, failing the render with what to do instead
*/}}
{{- define "ontrack.mcp.validate" -}}
{{- if hasKey .Values.ontrack.mcp "keycloak" }}
{{- fail "ontrack.mcp.keycloak is removed (chart 6.7.0): Yontrack 6.1 is the OAuth authorization server of its MCP clients, which need no OIDC client at the identity provider any longer. Remove ontrack.mcp.keycloak from the values, and the yontrack-mcp client from the realm (see \"Upgrading to 6.7\" in the README of the chart)." }}
{{- end }}
{{- end }}
