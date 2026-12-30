"""Rebuild the Iceberg maintenance test tables. Only touches the iceberg-lab bucket and the "lab" namespace.

Each history is written with a throwaway local catalog, so snapshots can carry past dates,
and the finished table is then registered in the REST catalog.
Usage: generate.py [table ...]   (no argument: every table)
"""
import datetime as dt, json, multiprocessing as mp, os, sys, time, types, urllib.request, uuid
import numpy as np, pyarrow as pa
import pyiceberg.table.metadata as metadata, pyiceberg.table.snapshots as snapshots, pyiceberg.table.update as update
from pyiceberg.catalog import load_catalog
from pyiceberg.exceptions import NoSuchTableError
from s3fs import S3FileSystem

BUCKET, NS = "iceberg-lab", "lab"
S3 = os.environ["S3_ENDPOINT"]
KEY, SECRET = os.environ["AWS_ACCESS_KEY_ID"], os.environ["AWS_SECRET_ACCESS_KEY"]
IO = {"s3.endpoint": S3, "s3.access-key-id": KEY, "s3.secret-access-key": SECRET, "s3.region": "ap-northeast-2",
      "s3.path-style-access": "true", "py-io-impl": "pyiceberg.io.fsspec.FsspecFileIO"}

# commits, age of the first and last commit in days, files per commit, rows per file
SCENARIOS = {
    "healthy":        dict(commits=3, first=3, last=1, rows=4_500_000),
    "old_snapshots":  dict(commits=120, first=150, last=1),
    "many_manifests": dict(commits=1200, first=20, last=0.1),
    "small_files":    dict(commits=3, first=3, last=1, files=500),
    "all_problems":   dict(commits=1100, first=140, last=0.1),
    "delete_files":   dict(commits=20, first=10, last=1, rows=1000, deletes=15),
    "orphan_files":   dict(commits=10, first=10, last=1, orphans=200),
    "old_tagged":     dict(commits=30, first=90, last=1, tag=5),
    "gc_disabled":    dict(commits=30, first=90, last=1, props={"gc.enabled": "false"}),
}


def set_clock(when):
    snapshots.time = types.SimpleNamespace(time=when.timestamp)
    update.datetime = type("Clock", (dt.datetime,), {"now": classmethod(lambda cls, tz=None: when.astimezone(tz))})
    metadata.datetime = types.SimpleNamespace(datetime=update.datetime)


def rows(n, start, when):
    r = np.random.default_rng()
    return pa.table({"id": np.arange(start, start + n), "device_id": r.integers(0, 50, n),
                     "ts": pa.array(np.full(n, int(when.timestamp() * 1e6)), pa.timestamp("us", "UTC")),
                     "value": r.random(n), "raw": r.random(n)})


def trino(sql):
    q = urllib.request.Request(os.environ["TRINO_URL"] + "/v1/statement", sql.encode(), {"X-Trino-User": "iceberg-lab"})
    out = json.load(urllib.request.urlopen(q, timeout=60))
    while "nextUri" in out:
        out = json.load(urllib.request.urlopen(out["nextUri"], timeout=60))
    if "error" in out:
        raise RuntimeError(out["error"]["message"])


def build(name):
    s, t0 = SCENARIOS[name], time.time()
    rest = load_catalog("rest", type="rest", uri=os.environ["CATALOG_URI"], **IO)
    fs = S3FileSystem(key=KEY, secret=SECRET, client_kwargs={"endpoint_url": S3, "region_name": "ap-northeast-2"},
                      config_kwargs={"s3": {"addressing_style": "path"}})
    try:
        rest.drop_table((NS, name))
    except NoSuchTableError:
        pass
    root = f"{BUCKET}/{NS}/{name}"
    if fs.exists(root):
        fs.rm(root, recursive=True)

    db = f"/tmp/{name}-{uuid.uuid4().hex}.db"
    local = load_catalog("local", type="sql", uri=f"sqlite:///{db}", warehouse=f"s3://{BUCKET}", **IO)
    local.create_namespace(NS)
    now, files, n = dt.datetime.now(dt.timezone.utc), s.get("files", 1), s.get("rows", 100)
    split = "write.target-file-size-bytes"
    small = {split: str(n * 40)} if files > 1 else {}
    set_clock(now - dt.timedelta(days=s["first"]))
    table = local.create_table((NS, name), schema=rows(1, 0, now).schema, location=f"s3://{root}", properties={
        "write.metadata.delete-after-commit.enabled": "true", "write.metadata.previous-versions-max": "3",
        "write.delete.mode": "merge-on-read", "write.update.mode": "merge-on-read", **s.get("props", {}), **small})
    for i in range(s["commits"]):
        age = s["first"] - (s["first"] - s["last"]) * i / (s["commits"] - 1)
        when = now - dt.timedelta(days=age)
        set_clock(when)
        table.append(rows(n * files, i * n * files, when))
        if s.get("tag") == i + 1:
            table.manage_snapshots().create_tag(table.current_snapshot().snapshot_id, "keep_me").commit()
    if small:
        with table.transaction() as tx:
            tx.remove_properties(split)
    data = fs.ls(f"{root}/data")
    for i in range(s.get("orphans", 0)):
        fs.copy(data[0], f"{root}/data/orphan-{i:04d}.parquet")
    rest.register_table((NS, name), table.metadata_location)
    os.remove(db)
    for i in range(s.get("deletes", 0)):
        trino(f"DELETE FROM iceberg_lab.{NS}.{name} WHERE id % 100 = {i}")
    return f"{name}: ready in {time.time() - t0:.0f}s"


if __name__ == "__main__":
    names = sys.argv[1:] or list(SCENARIOS)
    if unknown := set(names) - set(SCENARIOS):
        sys.exit(f"unknown table: {', '.join(unknown)}. Choose from: {', '.join(SCENARIOS)}")
    rest = load_catalog("rest", type="rest", uri=os.environ["CATALOG_URI"], **IO)
    rest.create_namespace_if_not_exists(NS)
    with mp.get_context("spawn").Pool(3) as pool:
        for line in pool.imap_unordered(build, names):
            print(line, flush=True)
