# Zeppelin 0.12.1 for Trino
Apply components/applicationsets/zeppelin-appset.yaml to register the dev application.
The namespace is zeppelin. Shiro credentials come from the namespace-bound SealedSecret.
Restart the server after changing the secret (subPath mount).
The notebooks PVC holds both conf and notebook. Back it up before migration.
The JDBC-only pod template downloads trino-jdbc 470 from Maven Central with SHA-256 verification.
The interpreter shuts down after 30 idle minutes.

On a fresh PVC sign in at https://zeppelin.yahwang.site and create a JDBC interpreter named trino
with the default shared process option and the following properties.

| Property | Value |
|---|---|
| default.driver | io.trino.jdbc.TrinoDriver |
| default.url | jdbc:trino://dev-trino-trino.trino.svc.cluster.local:8080 |
| default.user | yahwang |
| common.max_count | 1000 |

Test a paragraph with the following SQL.

```sql
%trino
SELECT count(*) FROM tpch.tiny.orders
```
