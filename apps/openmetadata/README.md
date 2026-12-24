# OpenMetadata 1.9.11

https://openmetadata.yahwang.site

- Server: official Helm chart 1.9.11
- Database: `om_catalog` and `om_airflow` on the shared PostgreSQL
- Search: single-node OpenSearch 2.19.3
- Ingestion: dedicated Airflow (LocalExecutor, one task at a time), reachable only inside the namespace

Ingestion pipelines are created and scheduled in the OpenMetadata UI. Schedules use UTC.
The main Airflow (`apps/airflow3`) is not involved.

To ingest from a service with a NetworkPolicy, allow pods labelled `app: om-airflow` in namespace `openmetadata`.

## Data services
Both show the same Iceberg tables. They live in the OpenMetadata database, not in Git.
- `trino`: `iceberg` catalog through Trino, daily at 18:00 UTC. Use this one for profiling and data quality.
- `iceberg`: Nessie REST catalog `http://dev-nessie.common.svc.cluster.local:19120/iceberg`, branch `main`, daily at 18:15 UTC. Metadata only.
  Keep the placeholder OAuth2 client ID: Nessie ignores it, but without it 1.9.11 treats the connection as Hive and hangs.

## Login
Keycloak realm `dev-tools`, client `openmetadata`. The client secret is in `om-oidc` (Sealed Secret).
Self-signup is off: add a user in OpenMetadata before that person signs in.
Administrators are the e-mail local parts in `initialAdmins`.
