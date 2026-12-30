{{/*
Fully qualified app name: <release>-mariadb-vector, capped at 63 chars for DNS.
*/}}
{{- define "mariadb-vector.fullname" -}}
{{- printf "%s-mariadb-vector" .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Headless Service name. The base is cut shorter so the suffix always survives.
*/}}
{{- define "mariadb-vector.headlessName" -}}
{{- printf "%s-headless" (include "mariadb-vector.fullname" . | trunc 54 | trimSuffix "-") -}}
{{- end -}}

{{/*
Name of the Secret holding the generated root password.
*/}}
{{- define "mariadb-vector.secretName" -}}
{{- printf "%s-root-secret" (include "mariadb-vector.fullname" . | trunc 51 | trimSuffix "-") -}}
{{- end -}}

{{- define "mariadb-vector.image" -}}
{{- printf "docker.io/library/mariadb:%s" .Values.version -}}
{{- end -}}

{{/*
Selector labels. This feeds the StatefulSet's immutable spec.selector, so it is
kept to the single flat `app` label the repo's datastore charts use.
*/}}
{{- define "mariadb-vector.selectorLabels" -}}
app: {{ include "mariadb-vector.fullname" . }}
{{- end -}}
