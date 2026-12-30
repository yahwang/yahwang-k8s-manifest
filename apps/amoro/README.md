# Amoro 0.9.0-incubating (trial)

Iceberg table management UI and self-optimizing service. One small server pod, no optimizer, not exposed outside the cluster.

- Chart: `charts/amoro` in https://github.com/apache/amoro at tag `v0.9.0-incubating`
- Database: embedded Derby on an `emptyDir`. **Replacing the pod erases registered catalogs and settings.** Move to PostgreSQL before real use.
- Login: `admin`, password in the `amoro-admin` Sealed Secret. It is mounted as `conf/env.sh`, because the chart only takes a plain text password.

```bash
kubectl -n amoro get secret amoro-admin -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n amoro port-forward svc/amoro-rest 1630:1630   # http://localhost:1630
```

Do not let Amoro and Cryo optimize the same table: their commits can conflict.

The `common` Argo CD project cannot create namespaces, so on a new cluster run `kubectl create ns amoro` first.
