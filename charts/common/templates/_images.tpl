{{/*
Image reference. Tag falls back to the chart appVersion. A digest wins over the tag.
The caller passes a dict with the image values plus "root" set to the chart context,
because a library helper only sees what it is given.
Usage: {{ include "common.image" (dict "image" .Values.image "root" .) }}
*/}}
{{- define "common.image" -}}
{{- $img := .image -}}
{{- $repo := $img.repository -}}
{{- if $img.registry -}}
{{- $repo = printf "%s/%s" $img.registry $img.repository -}}
{{- end -}}
{{- if $img.digest -}}
{{- printf "%s@%s" $repo $img.digest -}}
{{- else -}}
{{- printf "%s:%s" $repo (default .root.Chart.AppVersion $img.tag) -}}
{{- end -}}
{{- end -}}
