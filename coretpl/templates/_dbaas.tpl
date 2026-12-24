{{/*
The namespace of the DBaaS installation, for spec.operatorNamespace of the DBaaS Operator CRs.
The DBaaS Operator runs next to the aggregator, so the namespace is read from API_DBAAS_ADDRESS,
http://<aggregator>.<namespace>[.<domain>]:<port>. The render fails when the second label of the
host is missing, empty, or all digits, as in an IP address, since none of those names a namespace.
Call it with the root context:
{{ include "coretpl.dbaasNamespace" $ }}
*/}}
{{- define "coretpl.dbaasNamespace" -}}
{{- $host := first (splitList ":" (last (splitList "://" .Values.API_DBAAS_ADDRESS))) -}}
{{- $parts := splitList "." $host -}}
{{- $namespace := "" -}}
{{- if ge (len $parts) 2 -}}
{{- $namespace = index $parts 1 -}}
{{- end -}}
{{- if or (eq $namespace "") (regexMatch "^[0-9]+$" $namespace) -}}
{{- fail (printf "API_DBAAS_ADDRESS %q names no namespace. Set it to http://<aggregator>.<namespace>:<port>." .Values.API_DBAAS_ADDRESS) -}}
{{- end -}}
{{- $namespace -}}
{{- end -}}

{{/*
Return "true" when DBaaS custom resources should be rendered.
The DBaaS CRD must be installed, and the service-namespace Role and RoleBinding
dbaas-operator-secrets must already exist. Cloud-Core creates those objects so
dbaas-operator can manage Secrets in the service namespace.

If the CRD is absent, or Role or RoleBinding dbaas-operator-secrets is missing,
return an empty string so callers can skip DBaaS CRs (same as disabled / false).
Call it with the root context:
{{- if include "coretpl.dbaasOperatorEnabled" $ }}
{{- if not (include "coretpl.dbaasOperatorEnabled" $) }}
*/}}
{{- define "coretpl.dbaasOperatorEnabled" -}}
{{- if .Capabilities.APIVersions.Has "dbaas.netcracker.com/v1" -}}
{{- $namespace := .Values.NAMESPACE | default .Release.Namespace -}}
{{- $role := lookup "rbac.authorization.k8s.io/v1" "Role" $namespace "dbaas-operator-secrets" -}}
{{- $roleBinding := lookup "rbac.authorization.k8s.io/v1" "RoleBinding" $namespace "dbaas-operator-secrets" -}}
{{- if and $role $roleBinding -}}
true
{{- end -}}
{{- end -}}
{{- end -}}
