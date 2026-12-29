# MariaDB Helm Chart

This Helm chart deploys a MariaDB cluster on Kubernetes, including master-slave replication. Below is a detailed guide to the configuration options available.

---

## Prerequisites
- Kubernetes 1.18+
- Helm 3.0+

---

## Add Helm Repository

Add the Helm repository by running:

```bash
helm repo add zopdev https://helm.zop.dev
helm repo update
```

For more details, see the [Helm Repository Documentation](https://helm.sh/docs/helm/helm_repo/).

---

## Install Helm Chart

To deploy the MariaDB Helm chart, use the following command:

```bash
helm install [RELEASE_NAME] zopdev/mariadb
```

Replace `[RELEASE_NAME]` with your desired release name. Example:

```bash
helm install my-mariadb zopdev/mariadb
```

You can override default values during installation by providing a `values.yaml` file.

Refer to the [Helm Install Documentation](https://helm.sh/docs/helm/helm_install/) for further details.

---

## Uninstall Helm Chart

To remove the MariaDB Helm chart and associated resources, run:

```bash
helm uninstall [RELEASE_NAME]
```

Example:

```bash
helm uninstall my-mariadb
```

Check the [Helm Uninstall Documentation](https://helm.sh/docs/helm/helm_uninstall/) for more information.

---

`helm uninstall` **keeps the data volumes and the passwords**, so installing again with the same release name in the same namespace picks both up. To start fresh, delete them:

```bash
kubectl delete pvc -l app=mariadb,release=[RELEASE_NAME]
kubectl delete secret [RELEASE_NAME]-mariadb-secrets
```

---

## Upgrading from 0.0.6

There is no in-place upgrade from 0.0.6 or earlier. Version 0.0.7 moves from MariaDB 10.3 to 11.8 on a different image, with another user ID and data folder. Export your data (`mariadb-dump`), install 0.0.7 as a new release, and import it there.

---

## Configuration

### Global Configuration

| Input | Type | Description | Default |
|-------|------|-------------|---------|
| `version` | String | MariaDB image tag (`docker.io/library/mariadb:<version>`) | `"11.8.10"` |
| `replication.enabled` | Bool | Run slaves that copy the master | `true` |
| `services` | List | Databases and users to create, as `name` and `database` | `[]` |

Passwords are generated on install, kept across upgrades, and stored in the Secret `<release>-mariadb-secrets`.

---

### Master Configuration

| Input | Type | Description | Default |
|-------|------|-------------|---------|
| `master.resources.requests.cpu` | String | CPU request | `"500m"` |
| `master.resources.requests.memory` | String | Memory request | `"256M"` |
| `master.resources.limits.cpu` | String | CPU limit | `"1500m"` |
| `master.resources.limits.memory` | String | Memory limit | `"1Gi"` |
| `master.persistence.size` | String | Size of the data volume. Cannot be changed after install | `"10Gi"` |

---

### Slave Configuration

| Input | Type | Description | Default |
|-------|------|-------------|---------|
| `slave.replicas` | Int | Number of slaves | `1` |
| `slave.resources.requests.cpu` | String | CPU request | `"500m"` |
| `slave.resources.requests.memory` | String | Memory request | `"256M"` |
| `slave.resources.limits.cpu` | String | CPU limit | `"1500m"` |
| `slave.resources.limits.memory` | String | Memory limit | `"1Gi"` |
| `slave.persistence.size` | String | Size of the data volume. Cannot be changed after install | `"10Gi"` |

A new slave first copies all data from the master, and stays out of service until that is done. If it is stopped halfway, it starts the copy over. A copy that takes longer than 2 minutes raises the `MariaDBDown` alert until it finishes.

A copy that hangs, for example because the connection to the master was lost, is not restarted automatically. If the used space on the slave stops growing for a long time, delete the pod to start the copy again:

```bash
kubectl exec <release>-slave-0 -c mariadb -- du -sh /var/lib/mysql
kubectl delete pod <release>-slave-0
```

`replication.enabled` can be changed at any time. The volumes of the slaves are kept when it is turned off, and they catch up when it is turned back on within 10 days.

The master keeps its binary logs for 10 days. A slave that was down for longer cannot catch up and raises the `MariaDBReplicationNotRunning` alert. Delete its volume and pod, and it copies the master again:

```bash
kubectl delete pvc data-<release>-slave-0 --wait=false
kubectl delete pod <release>-slave-0
```

---

### Services (Hostnames)

| Host | Use |
|------|-----|
| `<release>-mariadb` | Master: reads and writes |
| `<release>-slave` | Slaves: reads only |

---

## Databases and Users

Each entry in `services` creates a database, and a user that can only reach that database. `name` is the release name of the application that connects:

```yaml
services:
  - name: orders
    database: shop
```

The connection details are published in the ConfigMap `<release>-<database>-<name>-mariadb-configmap` and the Secret `<release>-<database>-<name>-mariadb-database-secret`.

The object names use dashes in place of any underscores in the database name. In the `service` and `cron-job` charts, `datastores.mariadb` therefore needs the **dashed** form (`my-shop` for a database called `my_shop`); `DB_NAME` still holds the real name:

```yaml
datastores:
  mariadb:
    - datastore: <release>
      database: my-shop
```

The user is created by a Job that runs again on every upgrade, so if it ever fails, fix the cause and run `helm upgrade`. Removing an entry from `services` leaves its database and user in place, so no data is lost by accident.

---

## Example `values.yaml`

```yaml
version: "11.8.10"

replication:
  enabled: true

master:
  resources:
    requests:
      cpu: "500m"
      memory: "256M"
    limits:
      cpu: "1500m"
      memory: "1Gi"
  persistence:
    size: 10Gi

slave:
  replicas: 1

  resources:
    requests:
      cpu: "500m"
      memory: "256M"
    limits:
      cpu: "1500m"
      memory: "1Gi"

  persistence:
    size: 10Gi
```

---

## Features
- Deploy MariaDB master-slave architecture on Kubernetes.
- Configurable master and slave resources and persistence.
- Health probes, metrics and alerts.
- Creates a database and user for each connecting application.
- [Vector search](https://mariadb.org/innovation-development/mariadb-vector/) is part of MariaDB 11.8. The `mariadb-vector` chart has it tuned, without replication.

---

## Pod Scheduling

`nodeSelector`, `tolerations` and `affinity` are passed straight through to the pod spec. All three are empty by default and render nothing, so leaving them unset changes nothing for an existing release.

They apply to both the master and the slave StatefulSet.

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

`affinity` takes a full [Affinity](https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/#affinity-and-anti-affinity) object. Note that setting it **replaces** the chart's default soft pod-anti-affinity (which spreads replicas across nodes) rather than merging with it — restate the anti-affinity alongside your own rules if you still want it.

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

- **DB_DIALECT** : Specifies the database dialect. Always set to “mariadb”
- **DB_USER**: Username used to connect to the MariaDB database.
- **DB_PORT** : Port number for the MariaDB server. Defaults to 3306.
- **DB_NAME** : Name of the specific MariaDB database to connect to.
- **DB_HOST** : Hostname or service name of the MariaDB server.
- **DB_PASSWORD** : Password for DB_USER ,stored securely in Kubernetes secrets.

---