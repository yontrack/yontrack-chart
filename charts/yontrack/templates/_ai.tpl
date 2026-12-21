{{/*
Environment of the AI assistant (`ontrack.config.extension.ai.*`), for the backend Deployment only: nothing at all
when the assistant is disabled. The contract migrations Job does not need it, the assistant being disabled there.
*/}}
{{- define "ontrack.ai.env" -}}
{{- $ai := .Values.ontrack.ai }}
{{- if $ai.enabled }}
{{- include "ontrack.ai.validate" . }}
- name: ONTRACK_CONFIG_EXTENSION_AI_ENABLED
  value: "true"
- name: ONTRACK_CONFIG_EXTENSION_AI_PROVIDER
  value: {{ $ai.provider | quote }}
- name: ONTRACK_CONFIG_EXTENSION_AI_MODELS
  value: {{ join "," $ai.models | quote }}
{{- /* Values left to null (or empty) are not rendered, so that the defaults of Yontrack apply */}}
{{- $caps := $ai.caps }}
{{- $scalars := list
    (list "DEFAULT_MODEL" $ai.defaultModel)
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
{{- $scalars = concat $scalars (list
    (list "ANTHROPIC_BASE_URL" $anthropic.baseUrl)
    (list "ANTHROPIC_MAX_TOKENS" $anthropic.maxTokens)) }}
{{- if eq $anthropic.variant "FOUNDRY" }}
{{- $foundry := $anthropic.foundry }}
{{- $scalars = concat $scalars (list
    (list "ANTHROPIC_VARIANT" "FOUNDRY")
    (list "ANTHROPIC_FOUNDRY_RESOURCE" $foundry.resource)
    (list "ANTHROPIC_FOUNDRY_AUTHENTICATION" $foundry.authentication)) }}
{{- if eq $foundry.authentication "ENTRA_ID" }}
{{- $entraId := $foundry.entraId }}
{{- $scalars = concat $scalars (list
    (list "ANTHROPIC_FOUNDRY_ENTRA_ID_TENANT_ID" $entraId.tenantId)
    (list "ANTHROPIC_FOUNDRY_ENTRA_ID_CLIENT_ID" $entraId.clientId)
    (list "ANTHROPIC_FOUNDRY_ENTRA_ID_AUTHORITY_HOST" $entraId.authorityHost)) }}
{{- if $entraId.workloadIdentity.enabled }}
{{- $scalars = append $scalars (list "ANTHROPIC_FOUNDRY_ENTRA_ID_FEDERATED_TOKEN_FILE" $entraId.workloadIdentity.federatedTokenFile) }}
{{- end }}
{{- end }}
{{- end }}
{{- else if eq $ai.provider "bedrock" }}
{{- $scalars = concat $scalars (list
    (list "BEDROCK_REGION" $ai.bedrock.region)
    (list "BEDROCK_ENDPOINT" $ai.bedrock.endpoint)
    (list "BEDROCK_MAX_TOKENS" $ai.bedrock.maxTokens)) }}
{{- else if eq $ai.provider "openai-compatible" }}
{{- $scalars = append $scalars (list "OPENAI_COMPATIBLE_BASE_URL" $ai.openaiCompatible.baseUrl) }}
{{- end }}
{{- include "ontrack.ai.scalarsEnv" $scalars }}
{{- if eq $ai.provider "openai-compatible" }}
{{- include "ontrack.ai.secretEnv" (dict "name" "OPENAI_COMPATIBLE_API_KEY" "ref" $ai.openaiCompatible.apiKey) }}
{{- end }}
{{- if eq $ai.provider "anthropic" }}
{{- include "ontrack.ai.secretEnv" (dict "name" "ANTHROPIC_API_KEY" "ref" $ai.anthropic.apiKey) }}
{{- $entraId := $ai.anthropic.foundry.entraId }}
{{- if and (eq (include "ontrack.ai.entraId" .) "true") (not $entraId.workloadIdentity.enabled) }}
{{- include "ontrack.ai.secretEnv" (dict "name" "ANTHROPIC_FOUNDRY_ENTRA_ID_CLIENT_SECRET" "ref" $entraId.clientSecret) }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}

{{/*
"true" when the AI assistant calls Claude on Foundry with a token from Entra ID
*/}}
{{- define "ontrack.ai.entraId" -}}
{{- $ai := .Values.ontrack.ai }}
{{- and $ai.enabled (eq $ai.provider "anthropic") (eq $ai.anthropic.variant "FOUNDRY") (eq $ai.anthropic.foundry.authentication "ENTRA_ID") -}}
{{- end }}

{{/*
Labels of the backend pod for the AI assistant: the AKS workload identity, when it is used
*/}}
{{- define "ontrack.ai.podLabels" -}}
{{- if and (eq (include "ontrack.ai.entraId" .) "true") .Values.ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled }}
azure.workload.identity/use: "true"
{{- end }}
{{- end }}

{{/*
Variables of the AI assistant from a list of (suffix, value) pairs, skipping the null and empty values
*/}}
{{- define "ontrack.ai.scalarsEnv" -}}
{{- range . }}
{{- $value := index . 1 }}
{{- /* A number of a values file is a float64, which toString would render as 3e+06 */}}
{{- if kindIs "float64" $value }}{{ $value = int64 $value }}{{ end }}
{{- if not (or (kindIs "invalid" $value) (eq (toString $value) "")) }}
- name: ONTRACK_CONFIG_EXTENSION_AI_{{ index . 0 }}
  value: {{ $value | toString | quote }}
{{- end }}
{{- end }}
{{- end }}

{{/*
A variable of the AI assistant read from an existing Secret, when the Secret is set
*/}}
{{- define "ontrack.ai.secretEnv" -}}
{{- if .ref.existingSecret }}
- name: ONTRACK_CONFIG_EXTENSION_AI_{{ .name }}
  valueFrom:
    secretKeyRef:
      name: {{ .ref.existingSecret | quote }}
      key: {{ .ref.existingSecretKey | quote }}
{{- end }}
{{- end }}

{{/*
Checks of an enabled AI assistant, before Yontrack checks them again at startup
*/}}
{{- define "ontrack.ai.validate" -}}
{{- $ai := .Values.ontrack.ai }}
{{- if not (has $ai.provider (list "anthropic" "bedrock" "openai-compatible")) }}
{{- fail "ontrack.ai.provider must be anthropic, bedrock or openai-compatible when ontrack.ai.enabled is true" }}
{{- end }}
{{- $models := $ai.models | default list }}
{{- if not $models }}
{{- fail "ontrack.ai.models is required when ontrack.ai.enabled is true" }}
{{- end }}
{{- if $ai.defaultModel }}
{{- if not (has $ai.defaultModel $models) }}
{{- fail (printf "ontrack.ai.defaultModel (%s) must be one of ontrack.ai.models" $ai.defaultModel) }}
{{- end }}
{{- else if gt (len $models) 1 }}
{{- fail "ontrack.ai.defaultModel is required when ontrack.ai.models lists several" }}
{{- end }}
{{- if eq $ai.provider "anthropic" }}
{{- $anthropic := $ai.anthropic }}
{{- $foundry := $anthropic.foundry }}
{{- $isFoundry := eq $anthropic.variant "FOUNDRY" }}
{{- if $isFoundry }}
{{- if eq (empty $foundry.resource) (empty $anthropic.baseUrl) }}
{{- fail "exactly one of ontrack.ai.anthropic.foundry.resource and ontrack.ai.anthropic.baseUrl must be set for Claude on Foundry" }}
{{- end }}
{{- end }}
{{- if and $isFoundry (eq $foundry.authentication "ENTRA_ID") }}
{{- $entraId := $foundry.entraId }}
{{- if not (and $entraId.tenantId $entraId.clientId) }}
{{- fail "ontrack.ai.anthropic.foundry.entraId.tenantId and clientId are required for the ENTRA_ID authentication" }}
{{- end }}
{{- if eq (empty $entraId.clientSecret.existingSecret) (not $entraId.workloadIdentity.enabled) }}
{{- fail "exactly one of ontrack.ai.anthropic.foundry.entraId.clientSecret.existingSecret and ontrack.ai.anthropic.foundry.entraId.workloadIdentity.enabled must be set for the ENTRA_ID authentication" }}
{{- end }}
{{- else if not $anthropic.apiKey.existingSecret }}
{{- fail "ontrack.ai.anthropic.apiKey.existingSecret is required (the Secret holding the API key; the chart never takes a key as a plain value)" }}
{{- end }}
{{- else if eq $ai.provider "bedrock" }}
{{- if not $ai.bedrock.region }}
{{- fail "ontrack.ai.bedrock.region is required" }}
{{- end }}
{{- else if not $ai.openaiCompatible.baseUrl }}
{{- fail "ontrack.ai.openaiCompatible.baseUrl is required" }}
{{- end }}
{{- end }}
