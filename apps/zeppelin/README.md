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

## Python 3.12
The pod template has a separate branch for an interpreter named exactly onepredict-site.
Its init container installs Python 3.12.12 and pinned packages (PyIceberg 0.10.0) on the onepredict-site-work PVC.
The first start downloads them from GitHub and PyPI. Later starts reuse the PVC.
The pod requests 100m CPU and 2Gi and is limited to 4 CPU and 8Gi.

Create an interpreter named onepredict-site in the python group with the default shared process option
and the following properties.

| Property | Value |
|---|---|
| zeppelin.python | /work/py312/bin/python |
| zeppelin.python.useIPython | false |

Keep files under /work. Everything else is lost when the interpreter shuts down.

Test a paragraph with the following code.

```python
%onepredict-site
import sys, pyiceberg
print(sys.version, pyiceberg.__version__)
```
