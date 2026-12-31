# iceberg-lab

Iceberg tables that need maintenance, for trying Cryo, Amoro or Trino on. Nothing here cleans them automatically.
They live in their own REST catalog because Nessie's REST API shows only the latest snapshot.

| Table (`iceberg_lab.lab.*`) | Problem |
|---|---|
| `healthy` | None, for comparison |
| `old_snapshots` | 120 snapshots, oldest 150 days |
| `many_manifests` | 1,200 manifests, oldest snapshot 20 days |
| `small_files` | 1,500 tiny files |
| `all_problems` | 1,100 tiny files, manifests and snapshots, oldest 140 days |
| `delete_files` | 300 delete files |
| `orphan_files` | 200 files no snapshot uses (the files themselves are new) |
| `old_tagged` | Old snapshots, one tagged `keep_me` |
| `gc_disabled` | Old snapshots, `gc.enabled=false`. Cryo should refuse to clean it; Trino 470 may ignore the setting |

Put every table back to this state (deletes and rebuilds them, about 10 minutes):

    kubectl -n iceberg-lab create job reset-$(date +%s) --from=cronjob/reset-tables

The catalogs `bronze` (port 8182) and `silver` (port 8183) run in the same pod and store under `s3://iceberg-lab/bronze/`
and `s3://iceberg-lab/silver/`. Both hold `sales.orders` and `sales.customers`, to check that tools keep tables with the
same name apart. The reset job does not touch them.

The Trino catalog `iceberg_lab` allows a retention of 0, so recent snapshots and files can be removed too.
The S3 key is in the `iceberg-lab-s3` Secret and works only on the `iceberg-lab` bucket.
The namespace must exist before the first sync: `kubectl create ns iceberg-lab`.
