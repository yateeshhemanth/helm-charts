{{/*
Probe block: strips the "enabled" flag before rendering.
Usage: {{ include "app.probe" .Values.livenessProbe }}
*/}}
{{- define "app.probe" -}}
{{- $p := omit . "enabled" -}}
{{- toYaml $p -}}
{{- end -}}
