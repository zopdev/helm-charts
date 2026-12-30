{{/*
Fully qualified app name: <release>-mariadb-duckdb, capped at 63 chars for DNS.
*/}}
{{- define "mariadb-duckdb.fullname" -}}
{{- printf "%s-mariadb-duckdb" .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Headless Service name. The base is cut shorter so the suffix always survives.
*/}}
{{- define "mariadb-duckdb.headlessName" -}}
{{- printf "%s-headless" (include "mariadb-duckdb.fullname" . | trunc 54 | trimSuffix "-") -}}
{{- end -}}

{{/*
Name of the Secret holding the generated root password.
*/}}
{{- define "mariadb-duckdb.secretName" -}}
{{- printf "%s-root-secret" (include "mariadb-duckdb.fullname" . | trunc 51 | trimSuffix "-") -}}
{{- end -}}

{{- define "mariadb-duckdb.image" -}}
{{- printf "ghcr.io/mariadb/duckdb:%s" .Values.version -}}
{{- end -}}

{{/*
Selector labels. This feeds the StatefulSet's immutable spec.selector, so it is
kept to the single flat `app` label the repo's datastore charts use.
*/}}
{{- define "mariadb-duckdb.selectorLabels" -}}
app: {{ include "mariadb-duckdb.fullname" . }}
{{- end -}}

{{/*
A Mi/Gi quantity as a plain number of Mi, so two of them can be compared.
*/}}
{{- define "mariadb-duckdb.toMi" -}}
{{- if hasSuffix "Gi" . -}}
{{- mul (trimSuffix "Gi" . | int) 1024 -}}
{{- else -}}
{{- trimSuffix "Mi" . | int -}}
{{- end -}}
{{- end -}}
