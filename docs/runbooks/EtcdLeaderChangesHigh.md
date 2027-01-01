# EtcdLeaderChangesHigh

Severity: warning

## What it means

An etcd member saw more than 3 leader changes in 15 minutes. Frequent elections slow down or block writes and often point to slow disks or network problems.

## How to check

- Check WAL fsync and backend commit latency.
- Check CPU and memory pressure on the server nodes.
- Check for members restarting: `increase(etcd_server_leader_changes_seen_total[1h])` together with process restarts.

## Common fixes

- Move etcd data to faster storage if fsync is slow.
- Reduce load from clients that write a lot, or defragment if the database is large.
