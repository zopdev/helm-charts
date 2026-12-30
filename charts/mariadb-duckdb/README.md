# MariaDB DuckDB Helm Chart

Deploys [MariaDB](https://mariadb.org/) with the [DuckDB storage engine](https://mariadb.org/innovation-development/mariadb-duckdb/): keep analytics tables in a fast columnar format next to your normal tables, and join the two in one query. Use it for reports, dashboards and totals over large tables.

> **Single node.** This chart runs one MariaDB server, with no replication or high availability. DuckDB replicas are not crash-safe, so replication is left out on purpose.

## Prerequisites

- Kubernetes 1.19+
- Helm 3+
- **Prometheus Operator CRDs** (`ServiceMonitor`, `PrometheusRule`) — required: the chart always renders both, so `helm install` fails on a cluster without them.

## Add Helm Repository

```bash
helm repo add zopdev https://helm.zop.dev
helm repo update
```

## Install Helm Chart

```bash
helm install [RELEASE_NAME] zopdev/mariadb-duckdb
```

---

## Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `version` | Image tag (`ghcr.io/mariadb/duckdb:<version>`). Use 11.8.10, 12.3.4, 13.1.2 or later | `11.8.10` |
| `diskSize` | Size of the PVC backing `/var/lib/mysql`. Cannot be changed after install | `10Gi` |
| `resources.requests.cpu` | CPU request | `500m` |
| `resources.requests.memory` | Memory request | `512Mi` |
| `resources.limits.cpu` | CPU limit | `2000m` |
| `resources.limits.memory` | Memory limit | `2Gi` |
| `duckdb.memoryLimit` | Memory DuckDB may use for queries. Must be lower than `resources.limits.memory` | `1Gi` |
| `customConfig` | Extra configuration in `my.cnf` format, loaded last | `""` |
| `services` | Databases and users to create, as a list of `name` and `database` | `[]` |

`customConfig` overrides everything the chart sets. It needs a section header:

```yaml
customConfig: |
  [mariadbd]
  innodb_buffer_pool_size=1G
```

---

## Using DuckDB tables

Add `ENGINE=DuckDB` to a table to store it in DuckDB. Tables without it are normal InnoDB tables:

```sql
CREATE TABLE sales (
  id BIGINT PRIMARY KEY,
  customer_id INT,
  amount DECIMAL(12,2),
  sold_on DATE
) ENGINE=DuckDB;

-- customers is a normal InnoDB table
SELECT c.region, SUM(s.amount) AS revenue
FROM sales s JOIN customers c ON c.id = s.customer_id
GROUP BY c.region;
```

`ALTER TABLE ... ENGINE=DuckDB` converts an existing table.

---

## Databases and users

Each entry in `services` creates a database, and a user that can only reach that database. `name` is the release name of the application that connects:

```yaml
services:
  - name: orders
    database: shop
```

The connection details are published for the application:

| Object | Keys |
|--------|------|
| ConfigMap `<release>-<database>-<name>-mariadb-configmap` | `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_DIALECT` |
| Secret `<release>-<database>-<name>-mariadb-database-secret` | `DB_USER`, `DB_PASSWORD` |

The object names use dashes in place of any underscores in the database name. In the `service` and `cron-job` charts, `datastores.mariadb` therefore needs the **dashed** form (`my-shop` for a database called `my_shop`); `DB_NAME` still holds the real name:

```yaml
datastores:
  mariadb:
    - datastore: <release>
      database: my-shop
```

The user is created by a Job that runs again on every upgrade, so if it ever fails, fix the cause and run `helm upgrade`. Removing an entry from `services` leaves its database and user in place, so no data is lost by accident.

### Root password

Generated on install and kept across upgrades:

```bash
kubectl get secret <release>-mariadb-duckdb-root-secret \
  -o jsonpath='{.data.mariadb-root-password}' | base64 --decode
```

---

## Good to know

- **Duplicate keys are accepted.** DuckDB tables record `PRIMARY KEY` and `UNIQUE` but do not enforce them. Keep tables that rely on uniqueness in InnoDB.
- **Use InnoDB for everyday app data.** DuckDB tables are for large scans, not for many small reads and writes.
- **Some SQL differs.** A query that touches a DuckDB table runs in DuckDB, which lacks some MariaDB functions (`SHA2`, `GROUP_CONCAT` and `DATE_FORMAT`, for example) and is stricter about `GROUP BY` and types.
- **Test your backups.** The MariaDB docs do not say whether `mariadb-backup` includes DuckDB tables.
- **The engine is new.** MariaDB calls it stable from 2.0.1 (December 2026), the version in the `11.8.10` image. The chart rejects earlier tags, which carry pre-release builds, and moving tags such as `11.8`, because a node can still have an older image cached under that name.

### Settings the chart changes

- `duckdb_memory_limit` is always set. By default DuckDB sizes it from the node's memory rather than the container's, and a large query can get the pod killed. Queries that need more spill to the data volume.
- `run_in_duckdb()` is turned off. The image enables it, and it gives any `SUPER` account direct file and network access. To turn it back on, set `duckdb_allow_run_in_duckdb=ON` in `customConfig`.

---

## Monitoring

A `mysqld-exporter` sidecar serves metrics on port `2121`, scraped by the shipped `ServiceMonitor`. The `PrometheusRule` alerts on the server being down, too many connections, high prepared statement use, restarts and high QPS.

---

## Uninstall

```bash
helm uninstall [RELEASE_NAME]
```

This **keeps the data volume and the root password**, so installing again with the same release name in the same namespace picks both up. To start fresh, delete them:

```bash
kubectl delete pvc -l app=<release>-mariadb-duckdb -n <namespace>
kubectl delete secret <release>-mariadb-duckdb-root-secret -n <namespace>
```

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
