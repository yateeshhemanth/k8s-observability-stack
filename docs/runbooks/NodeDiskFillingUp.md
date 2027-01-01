# NodeDiskFillingUp

Severity: warning

## What it means

A filesystem on a node has had less than 20% free space for 15 minutes. Read-only filesystems and tmpfs, overlay and similar types are ignored.

## How to check

- Check which directory is using the space: `df -h` and `du -xh / | sort -h | tail -n 20` on the node.
- Look at the trend in Grafana to see if it is growing quickly or has been flat for a while.
- Check `kubectl get pods -A --field-selector spec.nodeName=<node>` for pods that write a lot of logs or emptyDir data.

## Common fixes

- Delete old container images: `crictl rmi --prune` (or the runtime's equivalent).
- Rotate or truncate large container logs under `/var/log/pods`.
- Remove old backups, dumps or downloaded artifacts left on the node.
- If the data is expected to keep growing, expand the volume or move the data to another disk.
