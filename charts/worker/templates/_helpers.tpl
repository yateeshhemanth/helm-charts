{{/*
Probe block: strips the "enabled" flag before rendering.
*/}}
{{- define "worker.probe" -}}
{{- $p := omit . "enabled" -}}
{{- toYaml $p -}}
{{- end -}}

{{/*
Fail early on a bad workloadKind.
*/}}
{{- define "worker.validateKind" -}}
{{- if not (has .Values.workloadKind (list "Deployment" "StatefulSet")) -}}
{{- fail (printf "workloadKind must be Deployment or StatefulSet, got %q" .Values.workloadKind) -}}
{{- end -}}
{{- end -}}
