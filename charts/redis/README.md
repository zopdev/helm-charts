# Redis Helm Chart

The Redis Helm chart provides a simple and efficient way to deploy Redis instances in your Kubernetes cluster. It is optimized for scalability, persistence, and performance, making it suitable for caching, messaging, and data storage workloads.

---

## Prerequisites

- Kubernetes 1.19+  
- Helm 3+

---

## Add Helm Repository

Before deploying the Redis chart, add the repository to your Helm installation and update the repository index:

```bash
helm repo add zopdev https://helm.zop.dev
helm repo update
```

See [Helm Repository Documentation](https://helm.sh/docs/helm/helm_repo/) for more information.

---

## Install Helm Chart

To install the Redis Helm chart, execute the following command:

```bash
helm install [RELEASE_NAME] zopdev/redis
```

Replace `[RELEASE_NAME]` with the desired release name.

For example:

```bash
helm install my-redis zopdev/redis
```

To customize the deployment, use a custom `values.yaml` file or override values via command-line arguments.

See [Helm Install Documentation](https://helm.sh/docs/helm/helm_install/) for further details.

---

## Uninstall Helm Chart

To uninstall the Redis Helm chart and remove all associated Kubernetes resources, use:

```bash
helm uninstall [RELEASE_NAME]
```

For example:

```bash
helm uninstall my-redis
```

See [Helm Uninstall Documentation](https://helm.sh/docs/helm/helm_uninstall/) for additional details.

---

## Configuration

The Redis Helm chart provides a variety of configurable parameters. The table below outlines the key configurations:

| **Input**               | **Type**  | **Description**                                                                                  | **Default**           |
|--------------------------|-----------|--------------------------------------------------------------------------------------------------|-----------------------|
| `image`                  | `string`  | Docker image and tag for the Redis container.                                                    | `redis:6.2.13`       |
| `resources.requests.cpu` | `string`  | Minimum CPU resources required by the Redis container.                                           | `"500m"`             |
| `resources.requests.memory` | `string` | Minimum memory resources required by the Redis container.                                        | `"256M"`             |
| `resources.limits.cpu`   | `string`  | Maximum CPU resources the Redis container can use.                                               | `"1500m"`            |
| `resources.limits.memory` | `string` | Maximum memory resources the Redis container can use.                                            | `"1Gi"`              |
| `diskSize`               | `string`  | Size of the persistent volume claim (PVC) for storing Redis data.                               | `"10Gi"`             |
| `checkStreams` | `bool` | Export stream and consumer-group metrics (`redis_stream_*`) from the redis exporter. Off by default, because each scrape walks the keyspace. | `false` |
| `checkStreamsDbs` | `list` | DBs to scan for streams when `checkStreams` is `true`. Each scrape (every 30 s) walks every key in these DBs, on the Redis thread. On a large instance, list only the DBs that hold streams. | `[0..15]` |
| `checkStreamsPattern` | `string` | Glob of the stream keys to export, for example `orders:*`. A narrower one gives fewer series, not a cheaper scan. | `*` |
| `checkStreamsConsumers` | `bool` | Export the per-consumer metrics (`redis_stream_group_consumer_*`). Set `false` when consumers are named after pods and never deleted: each rollout then adds series for good. | `true` |
| `updateStrategy.type`    | `string`  | Update strategy for the deployment. Options: `RollingUpdate` or `Recreate`.                     | `RollingUpdate`      |

You can override these values in a `values.yaml` file or pass them as flags during installation.

---

### Example `values.yaml` File

```yaml
diskSize: "10Gi"

version: "6.2.13"

# Resource configuration
resources:
  requests:
    cpu: "500m"
    memory: "256M"
  limits:
    cpu: "1500m"
    memory: "1Gi"
```

To use this configuration, save it in a `values.yaml` file and apply it during installation:

```bash
helm install my-redis zopdev/redis -f values.yaml
```

---

## Features

- **Persistence:** Store Redis data across pod restarts using persistent volume claims.
- **Resource Optimization:** Define resource requests and limits to suit your workload and cluster capacity.
- **Rolling Updates:** Ensure zero downtime during updates with the default `RollingUpdate` strategy.
- **Customizable Configurations:** Flexibly tailor the deployment using Helm values.

---

## Advanced Usage

### Custom Persistent Volume Configuration

You can customize the persistent volume size and storage class for Redis data by updating the `values.yaml` file:

```yaml
diskSize: "50Gi"
storageClass: "fast-storage"
```

### Stream lag on Redis 6.2

Redis 6.2, the version this chart runs, does not report the lag of a consumer group. `redis_stream_group_lag` and `redis_stream_group_entries_read` are then always `0`, with any exporter version. Redis 7.0 and later report them.

On 6.2, use the time lag in seconds. It needs the default entry IDs (`XADD key *`), which start with a time in milliseconds:

```promql
(
  redis_stream_last_generated_id
  - on (namespace, pod, db, stream) group_right ()
  redis_stream_group_last_delivered_id
) / 1000
```

It is 0 when the group has read every entry. A group created from ID `0` that has read nothing shows a very large value.

### Upgrade to 0.0.8

**Save your data before you upgrade, or Redis starts empty.** Versions up to 0.0.7 mounted the volume at `/var/lib/redis`, but Redis writes its data to `/data`, so the data was never on the volume. 0.0.8 mounts the volume at `/data`, and the upgrade restarts the pod.

Copy the data to the volume, then upgrade straight away. Writes after the copy are lost, so stop the writers first:

```bash
kubectl exec <release>-redis-0 -c redis -- sh -c 'redis-cli save && cp /data/dump.rdb /var/lib/redis/'
helm upgrade <release> zopdev/redis --version 0.0.8
```

Later upgrades need no copy.

### Scaling Redis

To scale Redis pods or create replicas, adjust the configuration to enable clustering. For example, use a stateful set for Redis replicas or Sentinel for high availability.

---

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

---

## Contributing

We welcome contributions to improve this Helm chart. Please refer to the [CONTRIBUTING.md](../../CONTRIBUTING.md) file for contribution guidelines.

---

## Code of Conduct

To maintain a healthy and collaborative community, please adhere to our [Code of Conduct](../../CODE_OF_CONDUCT.md).

---

## License

This project is licensed under the [LICENSE](../../LICENSE). Please review it for terms of use.

---

## Connection Config

- **REDIS_PORT** : The port Redis is listening on.Default 6379.
- **REDIS_HOST** : The internal DNS hostname pointing to the Redis headless service.
- **REDIS_URL** : Full connection URL to Redis .

---