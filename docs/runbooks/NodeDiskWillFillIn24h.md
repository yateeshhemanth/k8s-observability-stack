# NodeDiskWillFillIn24h

Severity: warning

## What it means

A filesystem is under 40% free, and if it keeps filling at the rate seen over the last 6 hours it will run out of space within 24 hours. It can fire before NodeDiskFillingUp when a disk fills quickly.

## How to check

- Confirm the trend: `predict_linear(node_filesystem_avail_bytes{mountpoint="<mount>"}[6h], 86400)` in Prometheus.
- Find what is writing: `du -xh / | sort -h | tail` a few minutes apart, or check recent jobs, backups and log growth.
- Check whether a one-off job (backup, image pull, log export) caused the growth and has already finished.

## Common fixes

- Stop or clean up the process that is writing.
- Free space as for NodeDiskFillingUp.
- If the growth is normal for that workload, expand the disk before it fills.
