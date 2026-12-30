# Trino 470
Argo CD installs chart 1.37.0 and the network policy and SealedSecret from overlays/dev.
Only Trino pods, the zeppelin and cryo namespaces, and the OpenMetadata ingestion Airflow can reach the coordinator on TCP 8080.
The cluster CA is imported on startup for MinIO. Credentials are sealed specifically for trino/trino-minio.
Restart the deployments after rotating credentials or the CA.
Use SHOW CATALOGS and SELECT count(*) FROM tpch.tiny.orders to test the cluster.
