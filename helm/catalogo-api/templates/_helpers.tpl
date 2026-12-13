{{/*
Funciones reutilizables del chart (nombres y etiquetas estándar).
*/}}

{{/* Nombre corto del chart */}}
{{- define "catalogo-api.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/* Nombre completo: <release>-<chart>, máximo 63 caracteres (límite DNS) */}}
{{- define "catalogo-api.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/* Etiquetas comunes recomendadas por Kubernetes */}}
{{- define "catalogo-api.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{ include "catalogo-api.selectorLabels" . }}
app.kubernetes.io/version: {{ include "catalogo-api.imageTag" . | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: catalogo
environment: {{ .Values.config.APP_ENV | quote }}
{{- end }}

{{/* Etiquetas de selección (no deben cambiar entre versiones) */}}
{{- define "catalogo-api.selectorLabels" -}}
app.kubernetes.io/name: {{ include "catalogo-api.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/* Tag de la imagen: values.image.tag o, por defecto, appVersion */}}
{{- define "catalogo-api.imageTag" -}}
{{- .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{/* Nombre de la ServiceAccount */}}
{{- define "catalogo-api.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "catalogo-api.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}
