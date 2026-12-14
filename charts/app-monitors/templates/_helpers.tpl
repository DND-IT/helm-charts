{{/*
Fails the render when a value that every monitor depends on is missing.
*/}}
{{- define "app-monitors.validate" -}}
{{- $_ := required "app-monitors: .Values.team is required (routing tag)" .Values.team -}}
{{- $_ = required "app-monitors: .Values.app is required" .Values.app -}}
{{- $_ = required "app-monitors: .Values.env is required" .Values.env -}}
{{- $_ = required "app-monitors: .Values.repository is required (routing tag)" .Values.repository -}}
{{- end -}}

{{- define "app-monitors.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/part-of: {{ .Values.app }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "app-monitors.tags" -}}
- "env:{{ .Values.env }}"
- "service:{{ .Values.app }}"
- "repository:{{ .Values.repository }}"
- "managed-by:app-monitors"
{{- range .Values.extraTags }}
- {{ . | quote }}
{{- end }}
{{- end -}}

{{- define "app-monitors.kubeScope" -}}
kube_namespace:{{ required "app-monitors: .Values.scope.kubeNamespace is required by the workload, HPA and PDB monitors" .Values.scope.kubeNamespace }}
{{- end -}}

{{- define "app-monitors.sqsScope" -}}
{{- if not .Values.scope.sqsQueues -}}
{{- fail "app-monitors: .Values.scope.sqsQueues is required by the SQS monitors" -}}
{{- end -}}
env:{{ .Values.env }} AND ({{ range $i, $q := .Values.scope.sqsQueues }}{{ if $i }} OR {{ end }}queuename:{{ $q }}{{ end }})
{{- end -}}

{{- define "app-monitors.httpCheckScope" -}}
{{- if not .Values.scope.httpCheckInstances -}}
{{- fail "app-monitors: .Values.scope.httpCheckInstances is required by the URL unreachable monitor" -}}
{{- end -}}
env:{{ .Values.env }} AND ({{ range $i, $n := .Values.scope.httpCheckInstances }}{{ if $i }} OR {{ end }}instance:{{ $n }}{{ end }})
{{- end -}}

{{- define "app-monitors.apmScope" -}}
env:{{ .Values.env }} service:({{ join " OR " (.Values.scope.apmServices | default (list .Values.app)) }})
{{- end -}}

{{/*
Renders one DatadogMonitor. Every monitor template calls this, so the CR shape,
name, tags and options are defined once.

Takes a dict:
  root      the chart root context ($)
  monitor   the monitor's values block (.Values.monitors.<name>)
  signal    kebab-case suffix of the resource name, e.g. pod-restarts
  title     monitor title after "[<env>] <app> - "
  query     full Datadog query
  critical  critical threshold, the same number the query compares against
  message   alert text; no @-handles, routing is done on tags
  type      Datadog monitor type; optional, `query alert` when unset
*/}}
{{- define "app-monitors.monitor" -}}
{{- $v := .root.Values -}}
{{- include "app-monitors.validate" .root -}}
---
apiVersion: datadoghq.com/v1alpha1
kind: DatadogMonitor
metadata:
  name: {{ printf "%s-%s-%s" $v.app $v.env .signal }}
  labels:
    {{- include "app-monitors.labels" .root | nindent 4 }}
spec:
  name: {{ printf "[%s] %s - %s" $v.env $v.app .title | quote }}
  type: {{ .type | default "query alert" }}
  query: {{ .query | quote }}
  message: {{ .message | quote }}
  {{- with .monitor.priority }}
  priority: {{ . }}
  {{- end }}
  tags:
    - "team:{{ .monitor.team | default $v.team }}"
    {{- include "app-monitors.tags" .root | nindent 4 }}
    {{- with .monitor.severity }}
    - "severity:{{ . }}"
    {{- end }}
  options:
    thresholds:
      critical: {{ .critical | toString | quote }}
      {{- if hasKey .monitor "warning" }}
      warning: {{ .monitor.warning | toString | quote }}
      {{- end }}
      {{- if hasKey .monitor "criticalRecovery" }}
      criticalRecovery: {{ .monitor.criticalRecovery | toString | quote }}
      {{- end }}
      {{- if hasKey .monitor "warningRecovery" }}
      warningRecovery: {{ .monitor.warningRecovery | toString | quote }}
      {{- end }}
    notifyNoData: false
    {{- if hasKey .monitor "onMissingData" }}
    onMissingData: {{ .monitor.onMissingData }}
    {{- end }}
    {{- if hasKey .monitor "requireFullWindow" }}
    requireFullWindow: {{ .monitor.requireFullWindow }}
    {{- end }}
    {{- if hasKey .monitor "newGroupDelay" }}
    newGroupDelay: {{ .monitor.newGroupDelay }}
    {{- end }}
    renotifyInterval: {{ $v.renotifyInterval }}
    includeTags: true
{{- end -}}
