# CoreTPL

A Cloud-Core Uniform Library for Kubernetes deployments.

## Overview

CoreTPL is a Helm library chart designed to provide standardized templates and utilities for deploying applications in Kubernetes environments. It includes functionality for resource synchronization and deployment management.

## Usage

To integrate this library into your Helm chart, follow these steps:

1. Add CoreTPL as a dependency in your `Chart.yaml`:
```yaml
dependencies:
  - name: coretpl
    version: "<current version>"
    repository: "https://netcracker.github.io/qubership-core-bootstrap/"
```

2. Include the templates in your chart by creating a `corebootstrap.yaml` file in the `templates` directory with the following content:
```yaml
{{ include "coretpl.synchronizer.hooks" . }}
{{ include "coretpl.bootstrap.hooks" (dict "values" .) }}
```

3. To declare databases for the DBaaS Operator, take `spec.operatorNamespace` of the CRs from the
   `coretpl.dbaasNamespace` template. It returns the namespace part of `API_DBAAS_ADDRESS`, the second label
   of the host, and fails the render when that label is missing, empty, or all digits, as in an IP address:
```yaml
spec:
  operatorNamespace: {{ include "coretpl.dbaasNamespace" $ | quote }}
```

4. Render the DBaaS Operator CRs, and the mount of the Secret the operator creates, only where the cluster serves the
   operator API, so the chart still installs on clusters without it. `coretpl.dbaasOperatorEnabled` returns `true`
   there and an empty string elsewhere:
```yaml
{{- if include "coretpl.dbaasOperatorEnabled" $ }}
apiVersion: dbaas.netcracker.com/v1
kind: InternalDatabase
...
{{- end }}
```

5. `coretpl.bootstrap.hooks` renders the Consul access of the service where `coretpl.consulacl.enabled` returns `true`:
   in the Consul auth modes `hybrid` and `k8s`, on a cluster that serves the `ConsulACL` CRD. It renders:
   - a `ConsulACL` with the role `<NAMESPACE>_<SERVICE_NAME>_v2` and its policies, all in this resource: write to
     `config/<NAMESPACE>/<SERVICE_NAME>/`, `data/<NAMESPACE>/`, and sessions; read of `config/<NAMESPACE>/application/`,
     `logging/<NAMESPACE>/<SERVICE_NAME>/`, `bluegreen/`, and `composite/<composite>/`, where `<composite>` is
     `BASELINE_ORIGIN`, or `ORIGIN_NAMESPACE` when it is empty. The binding rule of cloud-core-configuration gives the
     role only to the ServiceAccount named `SERVICE_NAME`; a pod under `default` gets no role and cannot log in;
   - a `ConsulKV` for `config/<NAMESPACE>/<SERVICE_NAME>/`, `data/<NAMESPACE>/<SERVICE_NAME>/`, and
     `logging/<NAMESPACE>/<SERVICE_NAME>/`. Deleting it keeps the keys under them.

   A service that needs other rights sets `CORE_TPL_MS_CONSULACL_ENABLED: false` and renders its own resources. It
   takes `spec.operatorNamespace` from `coretpl.consulacl.operatorNamespace`, the namespace part of `CONSUL_URL`:
```yaml
{{- if include "coretpl.consulacl.enabled" . }}
apiVersion: netcracker.com/v1
kind: ConsulACL
spec:
  operatorNamespace: {{ include "coretpl.consulacl.operatorNamespace" . | quote }}
...
{{- end }}
```

   `coretpl.consulAuthMode` returns the mode and fails the render on a value other than `legacy`, `hybrid`, or `k8s`.
   `coretpl.consulacl.enabled` takes the mode from it, so such a value fails the render whether or not the cluster
   serves the `ConsulACL` CRD.

6. Render pod affinity and topology spread on a Deployment with `coretpl.affinity` and
   `coretpl.topologySpreadConstraints`. `AFFINITY` must be an object; the helpers substitute `SERVICE_NAME` in
   affinity and fill a default topology constraint from `CLOUD_TOPOLOGY_KEY` when `CLOUD_TOPOLOGIES` is empty:
```yaml
{{- with include "coretpl.affinity" . }}
{{ . | nindent 6 }}
{{- end }}
{{- with include "coretpl.topologySpreadConstraints" . }}
{{ . | nindent 6 }}
{{- end }}
```

## Configuration

The library requires the following configuration parameters:

| Parameter | Description                                           |
|-----------|-------------------------------------------------------|
| `DEPLOYMENT_SESSION_ID` | Unique identifier for the deployment session          |
| `APPLICATION_NAME` | Name of the application                               |
| `SERVICE_NAME` | Name of the service being deployed                    |
| `NAMESPACE` | Target deployment namespace                           |
| `CR_SYNCHRONIZER_IMAGE` | Image for the CR synchronizer. For a tag that moves, such as `latest`, see `CR_SYNCHRONIZER_IMAGE_PULL_POLICY` |
| `CR_SYNCHRONIZER_IMAGE_PULL_POLICY` | Pull policy of the CR synchronizer image: `Always`, `IfNotPresent`, or `Never` (default: `IfNotPresent`). With `IfNotPresent`, a node that already holds the image tag keeps running that copy, so set `Always` when `CR_SYNCHRONIZER_IMAGE` names a tag that moves, such as `latest`. Since 0.2.6 |
| `RESOURCE_POLLING_TIMEOUT` | Timeout for resource polling in seconds (default: 300) |
| `API_DBAAS_ADDRESS` | DBaaS aggregator address, `http://<aggregator>.<namespace>:<port>`. Needed only by `coretpl.dbaasNamespace` |
| `CONSUL_URL` | Consul address, `http://<consul>.<namespace>:<port>`. Needed where `coretpl.consulacl.enabled` returns `true`. The render fails when the second label of the host is missing, empty, or all digits |
| `CONSUL_AUTH_MODE` | Consul auth mode for testing only: `legacy`, `hybrid`, or `k8s`, matched exactly; overrides `M2M_AUTH_MODE`. Needed by `coretpl.consulAuthMode` and `coretpl.consulacl.enabled` |
| `M2M_AUTH_MODE` | Consul auth mode when `CONSUL_AUTH_MODE` is empty, matched case-insensitively with surrounding whitespace ignored, as the services read it; `legacy` when both are empty |
| `ORIGIN_NAMESPACE` | Names the policy `<ORIGIN_NAMESPACE>_<SERVICE_NAME>_read_bluegreen_v2` (read of `bluegreen/`) of the Consul role, and is the composite of step 5 when `BASELINE_ORIGIN` is empty |
| `BASELINE_ORIGIN` | On a satellite, the composite whose `composite/<BASELINE_ORIGIN>/` the Consul role of step 5 reads |
| `CORE_TPL_MS_CONSULACL_ENABLED` | `false` turns off the Consul access of step 5; any other value or unset keeps it |
| `AFFINITY` | Kubernetes affinity object for `coretpl.affinity`. Use `SERVICE_NAME` where a workload name is needed. Since 0.2.7 |
| `CLOUD_TOPOLOGIES` | Topology spread constraints for `coretpl.topologySpreadConstraints`. Supply `topologyKey` per entry; optional `maxSkew`, `whenUnsatisfiable`, `minDomains`, `matchLabelKeys`. Since 0.2.7 |

## Version Information

All library versions are available in the [Helm Repository](https://netcracker.github.io/qubership-core-bootstrap/index.yaml)

## How to release new version

To release a new version of the library, follow these steps:

1. Increase the version number in `Chart.yaml`
2. Push your changes to the `main` branch
3. Trigger the [Coretpl Helm Library Release](https://github.com/Netcracker/qubership-core-bootstrap/actions/workflows/coretpl---publish-release.yaml) workflow

The workflow will automatically build and publish the new version to the Helm repository.

