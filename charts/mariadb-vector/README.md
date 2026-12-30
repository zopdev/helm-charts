# MariaDB Vector Helm Chart

Deploys [MariaDB](https://mariadb.org/) set up for [vector search](https://mariadb.org/innovation-development/mariadb-vector/): store embeddings next to your relational data and find the closest matches with SQL. Use it for semantic search, recommendations and retrieval-augmented generation (RAG).

> **Single node.** This chart runs one MariaDB server, with no replication or high availability.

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
helm install [RELEASE_NAME] zopdev/mariadb-vector
```

---

## Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `version` | Image tag (`docker.io/library/mariadb:<version>`). Vector search needs 11.8 or later | `11.8.10` |
| `diskSize` | Size of the PVC backing `/var/lib/mysql`. Cannot be changed after install | `10Gi` |
| `resources.requests.cpu` | CPU request | `500m` |
| `resources.requests.memory` | Memory request | `512Mi` |
| `resources.limits.cpu` | CPU limit | `2000m` |
| `resources.limits.memory` | Memory limit | `2Gi` |
| `vector.cacheSize` | Memory cap for **each** vector index (`mhnsw_max_cache_size`) | `256Mi` |
| `customConfig` | Extra configuration in `my.cnf` format, loaded last | `""` |
| `services` | Databases and users to create, as a list of `name` and `database` | `[]` |

`customConfig` overrides everything the chart sets. It needs a section header:

```yaml
customConfig: |
  [mariadbd]
  innodb_buffer_pool_size=1G
```

---

## Using vector search

Vector search is part of the server, so there is nothing to enable. Match `VECTOR(n)` to the number of dimensions your embedding model produces:

```sql
CREATE TABLE documents (
  id BIGINT UNSIGNED PRIMARY KEY,
  content TEXT,
  embedding VECTOR(1536) NOT NULL,
  VECTOR INDEX (embedding) DISTANCE=cosine
);

INSERT INTO documents VALUES (1, 'a document', VEC_FromText('[0.12, ...]'));

SELECT id, content FROM documents
ORDER BY VEC_DISTANCE_COSINE(embedding, VEC_FromText('[0.11, ...]'))
LIMIT 10;
```

The index is only used for an `ORDER BY` on the plain distance function plus a `LIMIT`, and only when the function matches the index's `DISTANCE`. Anything else scans the whole table; check with `EXPLAIN`.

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
kubectl get secret <release>-mariadb-vector-root-secret \
  -o jsonpath='{.data.mariadb-root-password}' | base64 --decode
```

---

## Good to know

- MariaDB stores and searches embeddings but does not create them. Your application gets them from an embedding model.
- A table can have one vector index, and the indexed column must be `NOT NULL`.
- **Size the memory for all indexes together.** `vector.cacheSize` applies to each one and the chart cannot know how many you create. Keep `resources.limits.memory` above *number of indexes × `vector.cacheSize`* + `innodb_buffer_pool_size` (128 MB by default) + about 512 MB. The defaults fit about 5 indexes with full caches.

---

## Monitoring

A `mysqld-exporter` sidecar serves metrics on port `2121`, scraped by the shipped `ServiceMonitor`. The `PrometheusRule` alerts on the server being down, too many connections, high prepared statement use, slow queries, restarts and high QPS.

---

## Uninstall

```bash
helm uninstall [RELEASE_NAME]
```

This **keeps the data volume and the root password**, so installing again with the same release name in the same namespace picks both up. To start fresh, delete them:

```bash
kubectl delete pvc -l app=<release>-mariadb-vector -n <namespace>
kubectl delete secret <release>-mariadb-vector-root-secret -n <namespace>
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
