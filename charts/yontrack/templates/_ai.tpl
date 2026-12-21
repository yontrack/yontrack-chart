{{/*
Environment of the AI assistant (`ontrack.config.extension.ai.*`), for the backend Deployment only: nothing at all
when the assistant is disabled. The contract migrations Job does not need it, the assistant being disabled there.

Each variable is a (suffix, value) pair, or a (suffix, secret reference) pair for a credential. Values left to null
(or empty) are not rendered, so that the defaults of Yontrack apply, and neither are the variables set in ontrack.env
or ontrack.envMap.
*/}}
{{- define "ontrack.ai.env" -}}
{{- $ai := .Values.ontrack.ai }}
{{- if $ai.enabled }}
{{- include "ontrack.ai.validate" . }}
{{- $caps := $ai.caps }}
{{- $vars := list
    (list "ENABLED" "true")
    (list "PROVIDER" $ai.provider)
    (list "MODELS" (include "ontrack.ai.models" . | fromJsonArray | join ","))
    (list "DEFAULT_MODEL" (trim $ai.defaultModel))
    (list "TIMEOUT" $ai.timeout)
    (list "MAX_RETRIES" $ai.maxRetries)
    (list "SESSION_RETENTION" $ai.sessionRetention)
    (list "TURN_TIMEOUT" $ai.turnTimeout)
    (list "MAX_TURNS_PER_SESSION" $caps.maxTurnsPerSession)
    (list "MAX_TOOL_CALLS_PER_TURN" $caps.maxToolCallsPerTurn)
    (list "MAX_TOKENS_PER_TURN" $caps.maxTokensPerTurn)
    (list "DAILY_TOKEN_BUDGET" $caps.dailyTokenBudget)
    (list "TOOL_RESULT_MAX_SIZE" $caps.toolResultMaxSize)
    (list "MAX_MESSAGE_LENGTH" $caps.maxMessageLength)
    (list "MAX_REPLY_LENGTH" $caps.maxReplyLength) }}
{{- if eq $ai.provider "anthropic" }}
{{- $anthropic := $ai.anthropic }}
{{- $vars = concat $vars (list
    (list "ANTHROPIC_BASE_URL" $anthropic.baseUrl)
    (list "ANTHROPIC_MAX_TOKENS" $anthropic.maxTokens)) }}
{{- if eq $anthropic.variant "FOUNDRY" }}
{{- $foundry := $anthropic.foundry }}
{{- $vars = concat $vars (list
    (list "ANTHROPIC_VARIANT" "FOUNDRY")
    (list "ANTHROPIC_FOUNDRY_RESOURCE" $foundry.resource)
    (list "ANTHROPIC_FOUNDRY_AUTHENTICATION" $foundry.authentication)) }}
{{- end }}
{{- if eq (include "ontrack.ai.entraId" .) "true" }}
{{- $entraId := $anthropic.foundry.entraId }}
{{- $vars = concat $vars (list
    (list "ANTHROPIC_FOUNDRY_ENTRA_ID_TENANT_ID" $entraId.tenantId)
    (list "ANTHROPIC_FOUNDRY_ENTRA_ID_CLIENT_ID" $entraId.clientId)
    (list "ANTHROPIC_FOUNDRY_ENTRA_ID_AUTHORITY_HOST" $entraId.authorityHost)) }}
{{- if eq (include "ontrack.ai.workloadIdentity" .) "true" }}
{{- $vars = append $vars (list "ANTHROPIC_FOUNDRY_ENTRA_ID_FEDERATED_TOKEN_FILE" $entraId.workloadIdentity.federatedTokenFile) }}
{{- else }}
{{- $vars = append $vars (list "ANTHROPIC_FOUNDRY_ENTRA_ID_CLIENT_SECRET" $entraId.clientSecret) }}
{{- end }}
{{- else }}
{{- /* The API key is not used with Entra ID: no reference to its Secret then */}}
{{- $vars = append $vars (list "ANTHROPIC_API_KEY" $anthropic.apiKey) }}
{{- end }}
{{- else if eq $ai.provider "bedrock" }}
{{- $vars = concat $vars (list
    (list "BEDROCK_REGION" $ai.bedrock.region)
    (list "BEDROCK_ENDPOINT" $ai.bedrock.endpoint)
    (list "BEDROCK_MAX_TOKENS" $ai.bedrock.maxTokens)) }}
{{- else if eq $ai.provider "openai-compatible" }}
{{- $vars = concat $vars (list
    (list "OPENAI_COMPATIBLE_BASE_URL" $ai.openaiCompatible.baseUrl)
    (list "OPENAI_COMPATIBLE_API_KEY" $ai.openaiCompatible.apiKey)) }}
{{- end }}
{{- $userEnv := include "ontrack.backend.userEnv" . | fromJsonArray }}
{{- range $vars }}
{{- $name := printf "ONTRACK_CONFIG_EXTENSION_AI_%s" (index . 0) }}
{{- $value := index . 1 }}
{{- if not (has $name $userEnv) }}
{{- if kindIs "map" $value }}
{{- if $value.existingSecret }}
- name: {{ $name }}
  valueFrom:
    secretKeyRef:
      name: {{ $value.existingSecret | quote }}
      key: {{ $value.existingSecretKey | quote }}
{{- end }}
{{- else }}
{{- /* A number of a values file is a float64, which toString would render as 3e+06 */}}
{{- if kindIs "float64" $value }}{{ $value = int64 $value }}{{ end }}
{{- if not (or (kindIs "invalid" $value) (eq (toString $value) "")) }}
- name: {{ $name }}
  value: {{ $value | toString | quote }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Models of the AI assistant, trimmed and without the blank ones (as Yontrack reads them), as a JSON array
*/}}
{{- define "ontrack.ai.models" -}}
{{- $models := list }}
{{- range .Values.ontrack.ai.models | default list }}
{{- with trim (toString .) }}{{ $models = append $models . }}{{ end }}
{{- end }}
{{- toJson $models }}
{{- end }}

{{/*
"true" when the AI assistant calls Claude on Foundry with a token from Entra ID
*/}}
{{- define "ontrack.ai.entraId" -}}
{{- $ai := .Values.ontrack.ai }}
{{- and $ai.enabled (eq $ai.provider "anthropic") (eq $ai.anthropic.variant "FOUNDRY") (eq $ai.anthropic.foundry.authentication "ENTRA_ID") -}}
{{- end }}

{{/*
"true" when the token from Entra ID is got with the AKS workload identity of the pod
*/}}
{{- define "ontrack.ai.workloadIdentity" -}}
{{- and (eq (include "ontrack.ai.entraId" .) "true") .Values.ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled -}}
{{- end }}

{{/*
Labels of the backend pod for the AI assistant: the AKS workload identity, when it is used
*/}}
{{- define "ontrack.ai.podLabels" -}}
{{- if eq (include "ontrack.ai.workloadIdentity" .) "true" }}
azure.workload.identity/use: "true"
{{- end }}
{{- end }}

{{/*
Checks of an enabled AI assistant, before Yontrack checks them again at startup. The single-field ones use `required`;
the rules across several values `fail`.
*/}}
{{- define "ontrack.ai.validate" -}}
{{- $ai := .Values.ontrack.ai }}
{{- if not (has $ai.provider (list "anthropic" "bedrock" "openai-compatible")) }}
{{- fail "ontrack.ai.provider must be anthropic, bedrock or openai-compatible when ontrack.ai.enabled is true" }}
{{- end }}
{{- $models := include "ontrack.ai.models" . | fromJsonArray }}
{{- if not $models }}
{{- fail "ontrack.ai.models is required when ontrack.ai.enabled is true" }}
{{- end }}
{{- $defaultModel := trim $ai.defaultModel }}
{{- if $defaultModel }}
{{- if not (has $defaultModel $models) }}
{{- fail (printf "ontrack.ai.defaultModel (%s) must be one of ontrack.ai.models" $defaultModel) }}
{{- end }}
{{- else if gt (len $models) 1 }}
{{- fail "ontrack.ai.defaultModel is required when ontrack.ai.models lists several" }}
{{- end }}
{{- if eq $ai.provider "anthropic" }}
{{- $anthropic := $ai.anthropic }}
{{- if eq $anthropic.variant "FOUNDRY" }}
{{- if eq (empty $anthropic.foundry.resource) (empty $anthropic.baseUrl) }}
{{- fail "exactly one of ontrack.ai.anthropic.foundry.resource and ontrack.ai.anthropic.baseUrl must be set for Claude on Foundry" }}
{{- end }}
{{- end }}
{{- if eq (include "ontrack.ai.entraId" .) "true" }}
{{- $entraId := $anthropic.foundry.entraId }}
{{- if not (and $entraId.tenantId $entraId.clientId) }}
{{- fail "ontrack.ai.anthropic.foundry.entraId.tenantId and clientId are required for the ENTRA_ID authentication" }}
{{- end }}
{{- if eq (empty $entraId.clientSecret.existingSecret) (ne (include "ontrack.ai.workloadIdentity" .) "true") }}
{{- fail "exactly one of ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret and ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled must be set for the ENTRA_ID authentication" }}
{{- end }}
{{- else }}
{{- $_ := required "ontrack.ai.anthropic.apiKey.existingSecret is required (the Secret holding the API key; the chart never takes a key as a plain value)" $anthropic.apiKey.existingSecret }}
{{- end }}
{{- else if eq $ai.provider "bedrock" }}
{{- $_ := required "ontrack.ai.bedrock.region is required" $ai.bedrock.region }}
{{- else }}
{{- $_ := required "ontrack.ai.openaiCompatible.baseUrl is required" $ai.openaiCompatible.baseUrl }}
{{- end }}
{{- end }}
