{{/*
Name of the Secret an ExternalSecret writes to. Defaults to <fullname>-secrets.
Usage: {{ include "common.externalSecretTargetName" . }}
*/}}
{{- define "common.externalSecretTargetName" -}}
{{- $es := default dict .Values.externalSecret -}}
{{- $target := default dict $es.target -}}
{{- default (printf "%s-secrets" (include "common.fullname" .)) $target.name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
ExternalSecret (external-secrets.io/v1beta1). The chart does not create the
SecretStore, it only points at one.
*/}}
{{- define "common.externalSecret" -}}
{{- $es := .Values.externalSecret -}}
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: {{ include "common.fullname" . }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
spec:
  refreshInterval: {{ $es.refreshInterval | default "1h" | quote }}
  secretStoreRef:
    name: {{ required "externalSecret.secretStoreRef.name is required when externalSecret.enabled is true" $es.secretStoreRef.name | quote }}
    kind: {{ $es.secretStoreRef.kind | default "SecretStore" }}
  target:
    name: {{ include "common.externalSecretTargetName" . }}
    creationPolicy: {{ $es.target.creationPolicy | default "Owner" }}
    {{- with $es.target.template }}
    template:
      {{- toYaml . | nindent 6 }}
    {{- end }}
  {{- if and (not $es.data) (not $es.dataFrom) }}
  {{- fail "externalSecret needs at least one entry in data or dataFrom" }}
  {{- end }}
  {{- with $es.data }}
  data:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $es.dataFrom }}
  dataFrom:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end -}}

{{/*
NetworkPolicy for the chart's pods.
Ingress: default deny, then allow from pods in the same namespace and/or from
the ingress controller namespace, plus any extraIngress rules.
Egress: only restricted when networkPolicy.egress.enabled is true. Then DNS to
kube-system is allowed, plus extraEgress rules.
*/}}
{{- define "common.networkPolicy" -}}
{{- $np := .Values.networkPolicy -}}
{{- $ing := default dict $np.ingress -}}
{{- $eg := default dict $np.egress -}}
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: {{ include "common.fullname" . }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
spec:
  podSelector:
    matchLabels:
      {{- include "common.selectorLabels" . | nindent 6 }}
  policyTypes:
    - Ingress
    {{- if $eg.enabled }}
    - Egress
    {{- end }}
  {{- if or $ing.allowSameNamespace $ing.allowIngressController $ing.extraRules }}
  ingress:
    {{- if $ing.allowSameNamespace }}
    - from:
        - podSelector: {}
    {{- end }}
    {{- if $ing.allowIngressController }}
    - from:
        - namespaceSelector:
            matchLabels:
              {{- if $ing.ingressControllerNamespaceLabels }}
              {{- toYaml $ing.ingressControllerNamespaceLabels | nindent 14 }}
              {{- else }}
              kubernetes.io/metadata.name: {{ $ing.ingressControllerNamespace | default "ingress-nginx" | quote }}
              {{- end }}
          {{- with $ing.ingressControllerPodLabels }}
          podSelector:
            matchLabels:
              {{- toYaml . | nindent 14 }}
          {{- end }}
    {{- end }}
    {{- with $ing.extraRules }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- end }}
  {{- if $eg.enabled }}
  egress:
    {{- if $eg.allowDNS }}
    - to:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
      ports:
        - protocol: UDP
          port: 53
        - protocol: TCP
          port: 53
    {{- end }}
    {{- with $eg.extraRules }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- end }}
{{- end -}}

{{/*
Pod template annotations: user annotations, plus checksums so pods roll when the
chart-managed ConfigMap or the ExternalSecret spec changes.
Expects a dict with "root" (chart context) and "configMapPath" (template path of
the ConfigMap, empty to skip).
*/}}
{{- define "common.podAnnotations" -}}
{{- $root := .root -}}
{{- $anns := dict -}}
{{- if and .configMapPath $root.Values.configMap.create -}}
{{- $_ := set $anns "checksum/config" (include (print $root.Template.BasePath "/configmap.yaml") $root | sha256sum) -}}
{{- end -}}
{{- with $root.Values.externalSecret }}
{{- if .enabled }}
{{- $_ := set $anns "checksum/external-secret" (include "common.externalSecret" $root | sha256sum) }}
{{- end }}
{{- end }}
{{- with $root.Values.podAnnotations }}
{{- $anns = mergeOverwrite $anns (deepCopy .) }}
{{- end }}
{{- with $anns }}
annotations:
  {{- toYaml . | nindent 2 }}
{{- end -}}
{{- end -}}
