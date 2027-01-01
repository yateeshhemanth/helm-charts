{{/*
Pod security context defaults: non-root, RuntimeDefault seccomp.
Anything set in values is merged on top, values win.
Usage: {{ include "common.podSecurityContext" .Values.podSecurityContext }}
*/}}
{{- define "common.podSecurityContext" -}}
{{- $defaults := dict "runAsNonRoot" true "seccompProfile" (dict "type" "RuntimeDefault") -}}
{{- toYaml (mergeOverwrite $defaults (deepCopy (default dict .))) -}}
{{- end -}}

{{/*
Container security context defaults: no privilege escalation, read-only root fs,
drop all capabilities, non-root.
Usage: {{ include "common.containerSecurityContext" .Values.securityContext }}
*/}}
{{- define "common.containerSecurityContext" -}}
{{- $defaults := dict "allowPrivilegeEscalation" false "readOnlyRootFilesystem" true "runAsNonRoot" true "capabilities" (dict "drop" (list "ALL")) -}}
{{- toYaml (mergeOverwrite $defaults (deepCopy (default dict .))) -}}
{{- end -}}
