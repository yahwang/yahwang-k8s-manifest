# Cryo 0.2.1

Iceberg maintenance through the existing Trino. Internal only: no Ingress.

- Chart: `oci://ghcr.io/tech-pw/charts/cryo`
- Database: `cryo` on the shared PostgreSQL (`common-postgres-rw.common`), owner `cryo`
- Queue: Redis from the chart, no persistence
- Secrets: `cryo-secrets` (Sealed Secret). Keep `CRYO_SECRET_KEY`: it encrypts the credentials Cryo stores in its database.
- Pods reserve no CPU. Limits still apply.

The migration Job runs before the sync, so on a new cluster create the namespace and apply
`overlays/dev/resources/cryo-secrets.yaml` before the ApplicationSet.

Lakehouses, engines and maintenance presets live in the Cryo database, not in Git.
Trino allows this namespace in `apps/trino/overlays/dev/network.yaml`.
