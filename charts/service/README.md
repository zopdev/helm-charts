# Service Helm Chart

This Helm chart deploys a generic service with configurable components for Kubernetes. It provides a flexible template for deploying applications with features like health checks, resource management, monitoring, and alerting.

## Prerequisites

- Kubernetes 1.19+
- Helm 3+

## Get Helm Repository Info

```console
helm repo add zopdev https://helm.zop.dev
helm repo update
```

_See [`helm repo`](https://helm.sh/docs/helm/helm_repo/) for command documentation._

## Install Helm Chart

```console
helm install [RELEASE_NAME] zopdev/service
```

_See [configuration](#configuration) below._

_See [helm install](https://helm.sh/docs/helm/helm_install/) for command documentation._

## Uninstall Helm Chart

```console
helm uninstall [RELEASE_NAME]
```

This removes all the Kubernetes components associated with the chart and deletes the release.

_See [helm uninstall](https://helm.sh/docs/helm/helm_uninstall/) for command documentation._

## Configuration

### Basic Configuration

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `name` | string | Name of the service | `"hello-api"` |
| `replicaCount` | integer | Number of replicas to run | `2` |
| `image` | string | Docker container image with tag | `"zopdev/sample-go-api:latest"` |
| `httpPort` | integer | HTTP Port on which container runs its services | `8000` |
| `metricsPort` | integer | Metrics port for scraping the metrics from container | `2121` |
| `metricsScrapeInterval` | string | Time interval that metrics will be scraped | `"30s"` |

### Resource Configuration

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `minCPU` | string | Minimum CPU resources required | `"100m"` |
| `minMemory` | string | Minimum memory resources required | `"128M"` |
| `maxCPU` | string | Maximum CPU resources allowed | `"500m"` |
| `maxMemory` | string | Maximum memory resources allowed | `"512M"` |
| `minReplicas` | integer | Minimum number of replicas; `0` lets KEDA scale to zero | `2` |
| `maxReplicas` | integer | Maximum number of replicas | `4` |
| `minAvailable` | integer | Minimum number of pods that must be available during voluntary disruptions | `1` |

### Health Checks

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `livenessProbe.enable` | boolean | Whether to enable liveness probe | `false` |
| `livenessProbe.initialDelaySeconds` | integer | Initial delay for liveness probe | `3` |
| `livenessProbe.timeoutSeconds` | integer | Timeout for liveness probe | `3` |
| `livenessProbe.periodSeconds` | integer | Period for liveness probe | `10` |
| `livenessProbe.failureThreshold` | integer | Failure threshold for liveness probe | `3` |
| `readinessProbe.enable` | boolean | Whether to enable readiness probe | `false` |
| `readinessProbe.initialDelaySeconds` | integer | Initial delay for readiness probe | `3` |
| `readinessProbe.timeoutSeconds` | integer | Timeout for readiness probe | `3` |
| `readinessProbe.periodSeconds` | integer | Period for readiness probe | `10` |
| `readinessProbe.failureThreshold` | integer | Failure threshold for readiness probe | `3` |

### Environment Configuration

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `env` | map | Environment variables for the container | `{}` |
| `envList` | list | Environment variables as a list | `[]` |
| `envFrom.configmaps` | list | List of ConfigMaps to mount as environment variables | `[]` |
| `envFrom.secrets` | list | List of Secrets to mount as environment variables | `[]` |
| `command` | list | Container command (replaces the image's entrypoint) | `null` |
| `args` | list | Container arguments, passed to the image's entrypoint | `[]` |

### KEDA HTTP Add-on (scale to zero on requests)

Needs `keda.enabled: true` and the [KEDA HTTP add-on](https://keda.sh/http-add-on/) installed in the cluster. The chart creates an `InterceptorRoute` for the hosts and adds the add-on's `external-push` trigger to its `ScaledObject`. Send the hosts' traffic to the add-on's interceptor proxy, not to this chart's Service. An Ingress can only use a Service in its own namespace, so create an `ExternalName` Service in the app's namespace for `keda-add-ons-http-interceptor-proxy.<add-on namespace>.svc.cluster.local` and point the Ingress at it (the add-on's "autoscale an app" guide shows this). Don't set `nginx.host` with `keda.http.enabled`: that Ingress would bypass the interceptor, so the render fails. Set `minReplicas: 0` to let the app scale to zero when idle; KEDA then owns the replica count, so the Deployment doesn't set `replicas`, and the zero-replica alerts are skipped.

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `keda.http.enabled` | boolean | Route the app through the add-on and scale on its requests | `false` |
| `keda.http.hosts` | list | Hostnames the add-on routes to this service (required when enabled) | `[]` |
| `keda.http.scalerAddress` | string | The add-on's external scaler, `<service>.<namespace>:<port>`; the default matches the add-on's Helm chart installed in the `keda` namespace | `keda-add-ons-http-external-scaler.keda:9090` |
| `keda.http.concurrency` | integer | Target concurrent requests per replica; KEDA adds replicas above it | `100` |
| `keda.http.paused` | boolean | Hold the app at 0 replicas (KEDA `paused-replicas`) and answer every request with `pausedPage` (HTTP 503) | `false` |
| `keda.http.pausedPage` | string | HTML served while paused (at most 32768 characters) | a short "This app is paused" page |
| `keda.http.coldStart.fallbackService` | string | Service in the release namespace that answers requests while the app wakes from zero, such as a "starting" page. Empty: requests wait for the app | `""` |
| `keda.http.coldStart.fallbackPort` | integer | Port of `fallbackService` | `80` |
| `keda.http.coldStart.readinessTimeout` | string | How long a request waits for the app before the fallback answers it. Empty: the add-on's default, 30s when a fallback is set | `2s` |

### Volume Configuration

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `volumeMounts.emptyDir` | list | List of emptyDir volumes to mount | `[]` |
| `volumeMounts.configmaps` | list | List of ConfigMaps to mount | `[]` |
| `volumeMounts.secrets` | list | List of Secrets to mount | `[]` |
| `volumeMounts.pvc` | list | List of PVCs to mount | `[]` |

### Security Context Configuration

Security hardening is opt-in. When `securityContext` is not set, the chart preserves legacy behavior (no pod-level security context unless PVC volumes are used). When enabled, it applies pod-level and container-level hardening following Kubernetes security best practices.

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `securityContext.runAsNonRoot` | boolean | Enforce non-root execution | not set |
| `securityContext.runAsUser` | integer | UID for the pod | not set |
| `securityContext.runAsGroup` | integer | GID for the pod | not set |
| `securityContext.fsGroup` | integer | fsGroup for volume ownership | not set |
| `securityContext.fsGroupChangePolicy` | string | Policy for fsGroup ownership changes | not set |
| `securityContext.seccompProfile` | string | Seccomp profile type (e.g. `RuntimeDefault`) | not set |
| `securityContext.readOnlyRootFilesystem` | boolean | Make container filesystem read-only | not set |

When `securityContext` is enabled, the container also gets `allowPrivilegeEscalation: false` and `capabilities.drop: [ALL]` (unless `Containers.privileged` is true).

If the service mounts a PVC, set `fsGroup` (and `runAsUser`) when you enable `securityContext`. Without `securityContext` the chart sets `fsGroup: 1000` and `runAsUser: 1000` for PVC services; with it, those defaults are dropped and the pod runs as the image's user, which may lose write access to existing data.

### Alerting Configuration

The chart includes built-in infrastructure alerts using Prometheus rules. Alerts use rollout-aware expressions (via `changes()` on `kube_deployment_status_replicas_updated`) to avoid false positives during node upgrades, rolling updates, and scaling events.

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `alerts.enabled` | boolean | Create the PrometheusRule for this service (set to `false` to skip) | `true` |
| `alerts.standard.infra.unavailableReplicasThreshold` | integer | Alert if available replicas is less than desired (severity: warning) | `0` |
| `alerts.standard.infra.podRestartThreshold` | integer | Alert if pod restarts exceed threshold | `0` |
| `alerts.standard.infra.hpaNearingMaxPodThreshold` | integer | Alert if replica count exceeds threshold percentage | `80` |
| `alerts.standard.infra.serviceMemoryUtilizationThreshold` | integer | Alert if memory utilization exceeds threshold | `90` |
| `alerts.standard.infra.serviceCpuUtilizationThreshold` | integer | Alert if CPU utilization exceeds threshold | `90` |

#### Alert Severity and Behavior

| Alert | Severity | `for` Duration | Behavior |
|-------|----------|---------------|----------|
| `_pod_below_minimum_replicas` | warning | 10m | Only fires when replicas are below minimum **and** no rollout is in progress |
| `_unavailable_replicas` | warning | 10m | Only fires when replicas are unavailable **and** no rollout is in progress |
| `_deployment_has_zero_replicas` | critical | 5m | Fires on complete outage (zero replicas) |
| `_pod_restarts` | critical | instant | Fires when pod restarts exceed threshold in the configured time window |
| `_hpa_nearing_max_pod_count` | warning | instant | Fires when replica count nears HPA max |

Set any threshold to `-1` to disable the corresponding alert.

### Custom Alerts

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `alerts.custom[].name` | string | Name of the custom alert | `""` |
| `alerts.custom[].description` | string | Description of the alert | `""` |
| `alerts.custom[].alertRule` | string | Metric name exposed by /metric endpoint | `""` |
| `alerts.custom[].sumByLabel` | string | Metric events key | `""` |
| `alerts.custom[].percentile` | number | Percentile for histogram queries | `-1.0` |
| `alerts.custom[].labelValue` | string | Metric event name | `""` |
| `alerts.custom[].queryOperator` | string | Query operator for comparison | `">"` |
| `alerts.custom[].timeWindow` | string | Time window for the alert | `"5m"` |
| `alerts.custom[].threshold` | number | Threshold value for the alert | `0` |

## Example values.yaml

```yaml
# Name of the service
name: hello-api

# Number of replicas to run
replicaCount: 2

# Docker container image with tag
image: "zopdev/sample-go-api:latest"

extraAnnotations:

Containers:
  privileged: false

# Opt-in: uncomment to enable pod and container security hardening
# securityContext:
#   runAsNonRoot: true
#   runAsUser: 1000
#   runAsGroup: 1000
#   fsGroup: 1000
#   fsGroupChangePolicy: OnRootMismatch
#   seccompProfile: RuntimeDefault
#   readOnlyRootFilesystem: true

imagePullSecrets:
# - gcr-secrets
# - acr-secrets
# - ecr-secrets

# Port on which container runs its services
httpPort: 8000
metricsPort: 2121

ports: # Provide the ports on which container runs its services
# grpc: 9100

nginx:
  host:
  annotations:
  tlsHost:
  tlsSecretName:

metricsScrapeInterval: 30s

envFrom:
  secrets: [] #List of secrets
  configmaps: [] #List of Configmaps

# Resource allocations
minCPU: "100m"
minMemory: "128M"
maxCPU: "500m"
maxMemory: "512M"
minReplicas: 2
maxReplicas: 4
minAvailable: 1

# Whether application is a CLI service
cliService: false

# Heartbeat URL
heartbeatURL: ""

readinessProbe:
  enable: false
#  initialDelaySeconds: 3
#  timeoutSeconds: 3
#  periodSeconds: 10
#  failureThreshold: 3

livenessProbe:
  enable: false
#  initialDelaySeconds: 3
#  timeoutSeconds: 3
#  periodSeconds: 10
#  failureThreshold: 3

# All environment variables can be passed as a map
env:
# APP_NAME: hello-api

# Environment variables as a list (new format)
envList:
# - name: APP_NAME
#   value: hello-api
# - name: DB_HOST
#   value: localhost


appSecrets: false

command :

volumeMounts:
  emptyDir:
  #    - name: zopdev-emptydir
  configmaps:
  #    - name: zopdev-configmap
  #      mountPath: /etc/env
  #      configName:
  #      readOnly: true
  secrets:
  #    - name: zopdev-secret
  #      mountPath: /etc/secret
  #      readOnly: true
  #      secretName: 
  pvc:
#    - name: zopdev-volume
#      mountPath: /etc/data
#      pvcName: zopdev-pvc

alerts:
  enabled: true                                         # Set to false to skip creating the PrometheusRule for this service
  standard:
    infra:
      unavailableReplicasThreshold: 0                   # Alert if the available replicas is lesser than number of desired replicas
      podRestartThreshold: 0                            # Alert if the pod restarts goes beyond threshold over a 5-minute window.
      podRestartTimeWindow: "5m"                        # Time window  ,default "5m"
      hpaNearingMaxPodThreshold: 80                     # Alert if replica count crosses the threshold percentage of max pod count
      serviceMemoryUtilizationThreshold: 90             # Alert if service memory exceeds threshold
      serviceCpuUtilizationThreshold: 90                # Alert if service cpu exceeds threshold
      serviceCpuUtilizationTimeWindow: "5m"             # Time window for service cpu utilization
      healthCheckFailureThreshold: 50                   # Alert if  application health-check failures goes beyond 50 in a 5-minute window.
      healthCheckFailureTimeWindow: "5m"                # Time window  ,default "5m"
  custom:
  # - name: "Custom alert if user_created events goes below threshold for 5 min"
  #   description: "Custom alert if user_created events goes below threshold for 5 min"
  #   alertRule: "user_post_get_counter" # Metric Name exposed by /metric endpoint
  #   sumByLabel: "events" # Metric events key; can be empty string
  #   percentile: -1.0 #Percentile is useful for histogram queries
  #   labelValue: "user_created" # Metric Event Name; can be empty string
  #   queryOperator: <= # Query Operator, by default its `>`
  #   timeWindow: "5m"
  #   threshold: 1
  #   labels:
  #     severity: critical

  # initContainer can be used to run database migration or other types of initialization operation before deployment
  #initContainer:
  #  image:
  #  args: ["gofr migrate -method=UP -database=gorm"]
  #  env:
  #    cloud: "AWS"
  #  secrets:
  #   DB_PASSWORD: zs-test-postgresqldb-db-secret      # Secrets will be in the format env_variable: AWS_Secret_Name

# This section deals with creating custom dashboards for grafana
grafanaDashboard:
#  sample format for using json model
#  custom_dashboard.json: 
#  {"annotations":{"list":[{"builtIn":1,"datasource":"-- Grafana --","enable":true,"hide":true,"iconColor":"rgba(0, 211, 255, 1)","name":"Annotations & Alerts","target":{"limit":100,"matchAny":false,"tags":[],"type":"dashboard"},"type":"dashboard"}]},"editable":true,"gnetId":null,"graphTooltip":0,"id":27,"links":[],"panels":[],"schemaVersion":30,"style":"dark","tags":[],"templating":{"list":[]},"time":{"from":"now-6h","to":"now"},"timepicker":{},"timezone":"","title":"Custom dashboard","version":1} 

datastores:
  mysql:
  postgres:
  redis:
  solr:
  surrealdb:
  chromadb:
  mariadb:
  cockroachdb:
  cassandra:
  redisdistributed:
  scylladb:
  kafka:
  solrcloud:
```

## Features

- Configurable resource limits and requests
- Health monitoring with liveness and readiness probes
- Environment variable management
- Volume mounting support
- Prometheus metrics integration
- Rollout-aware alerting rules (suppresses false alerts during node upgrades and rolling updates)
- Custom alerting rules
- Opt-in pod and container security hardening (runAsNonRoot, seccomp, read-only filesystem, drop capabilities)
- Horizontal Pod Autoscaling
- Pod Disruption Budget
- Service monitoring
- Custom Grafana dashboards support

## Architecture

The service deployment includes:
- Application pods with configurable replicas
- Service for network access
- Horizontal Pod Autoscaler
- Pod Disruption Budget
- ServiceMonitor for Prometheus
- ConfigMaps and Secrets management
- Volume management
- Health check endpoints
- Metrics endpoints

## Pod Scheduling

`nodeSelector`, `tolerations` and `affinity` are passed straight through to the pod spec. All three are empty by default and render nothing, so leaving them unset changes nothing for an existing release.

Together they place the workload on a dedicated node pool — the `nodeSelector` picks the pool, the toleration gets past its taint:

```yaml
nodeSelector:
  workload: stateful

tolerations:
  - key: workload
    operator: Equal
    value: stateful
    effect: NoSchedule
```

`affinity` takes a full [Affinity](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#affinity-and-anti-affinity) object and is rendered verbatim.

## Graceful Shutdown

On SIGTERM most apps close their port at once, but kube-proxy keeps routing to the pod for a few more seconds. Callers then see `connection refused` or a hang on every rollout. A `preStop` sleep keeps the pod serving until routing has caught up:

```yaml
terminationGracePeriodSeconds: 45
preStopSleepSeconds: 10
```

The sleep counts against the grace period, so the grace period must exceed the sleep plus your longest in-flight request. The sleep needs Kubernetes 1.30+. Both values are empty by default and render nothing, so leaving them unset changes nothing for an existing release.

---

## Contributing

We welcome contributions to improve this Helm chart. Please refer to the [CONTRIBUTING.md](../../CONTRIBUTING.md) file for contribution guidelines.

## License

This project is licensed under the [LICENSE](../../LICENSE). Please review it for terms of use.

