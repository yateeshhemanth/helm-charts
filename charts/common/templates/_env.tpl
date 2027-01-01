{{/*
envFrom entries for a chart-managed ConfigMap plus referenced ConfigMaps/Secrets.
Usage: {{ include "common.envFrom" . }}
*/}}
{{- define "common.envFrom" -}}
{{- $refs := list -}}
{{- if .Values.configMap.create -}}
{{- $refs = append $refs (dict "configMapRef" (dict "name" (printf "%s-config" (include "common.fullname" .)))) -}}
{{- end -}}
{{- range .Values.envFromConfigMaps }}
{{- $refs = append $refs (dict "configMapRef" (dict "name" .)) -}}
{{- end -}}
{{- range .Values.envFromSecrets }}
{{- $refs = append $refs (dict "secretRef" (dict "name" .)) -}}
{{- end -}}
{{- with $refs }}
envFrom:
{{ toYaml . }}
{{- end }}
{{- end -}}

{{/*
Plain env list.
*/}}
{{- define "common.env" -}}
{{- with .Values.env }}
env:
{{ toYaml . }}
{{- end }}
{{- end -}}
