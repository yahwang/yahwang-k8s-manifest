# Cryo 0.2.1

Iceberg maintenance through the existing Trino. UI: https://cryo.yahwang.site (public address, Keycloak login).

- Chart: `oci://ghcr.io/tech-pw/charts/cryo`
- Database: `cryo` on the shared PostgreSQL (`common-postgres-rw.common`), owner `cryo`
- Queue: DB 10 of the shared Redis (`redis-master.cluster-config`). Harbor uses DB 0, 1 and 2, and shares the memory limit.
- Secrets: `cryo-secrets` (Sealed Secret). Keep `CRYO_SECRET_KEY`: it encrypts the credentials Cryo stores in its database.
- Pods reserve no CPU. Limits still apply.

The migration Job runs before the sync, so on a new cluster create the namespace and apply
`overlays/dev/resources/cryo-secrets.yaml` before the ApplicationSet.

Lakehouses, engines and maintenance presets live in the Cryo database, not in Git.
Trino allows this namespace in `apps/trino/overlays/dev/network.yaml`.

## Login
Keycloak realm `dev-tools`, client `cryo`. The client secret is `CRYO_OIDC_CLIENT_SECRET` in `cryo-secrets`.
Keep the client's Access Token Lifespan at 30 minutes. With 5 minutes or less (the realm default) the Cryo 0.2.1 UI refreshes tokens in an endless loop.
Groups `cryo-admin`, `cryo-operator` and `cryo-viewer` give the matching Cryo role. A user in none of them is refused.
