# EtcdNoLeader

Severity: critical

## What it means

An etcd member has had no leader for 1 minute. Without a leader, etcd cannot accept writes, so changes to the cluster fail.

## How to check

- Check whether etcd metrics are actually scraped. On RKE2 and K3s this needs `etcd-expose-metrics: true`.
- Check etcd pods or the etcd process on each server: `kubectl -n kube-system get pods -l component=etcd` or the RKE2 logs.
- Look for disk latency: `histogram_quantile(0.99, rate(etcd_disk_wal_fsync_duration_seconds_bucket[5m]))`. Slow disks cause lost elections.
- Check network connectivity between the servers.

## Common fixes

- Fix disk latency (etcd wants fast disks, ideally SSD).
- Fix network problems between members.
- Restart the failed member if it is stuck, one member at a time.
- If quorum is lost, restore from an etcd snapshot.
