# EtcdDatabaseSizeHigh

Severity: warning

## What it means

The etcd database is using more than 80% of its backend quota. When the quota is reached, etcd raises a NOSPACE alarm and refuses writes.

## How to check

- Compare size and quota: `etcd_mvcc_db_total_size_in_bytes / etcd_server_quota_backend_bytes`.
- Check `etcd_mvcc_db_total_size_in_use_in_bytes` as well. If it is much smaller than the total size, the space can be reclaimed by defragmentation.
- Look for objects that grow without limit, such as large numbers of Events, Secrets or CRD objects.

## Common fixes

- Compact and defragment etcd, one member at a time.
- Delete unused objects.
- Raise the quota only if the database really needs the space.
