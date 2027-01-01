# PodCrashLooping

Severity: warning

## What it means

A container has been in CrashLoopBackOff for at least 10 minutes. Kubernetes keeps restarting it, and the delay between restarts grows each time.

## How to check

- `kubectl -n <namespace> describe pod <pod>` to see the last exit code and events.
- `kubectl -n <namespace> logs <pod> -c <container> --previous` to see why the last run exited.
- Exit code 137 often means OOMKilled; check the memory limit. Exit code 1 or 2 is usually an application or configuration error.
- Check recent changes: a new image, ConfigMap, Secret or mounted volume.

## Common fixes

- Fix the configuration or roll back the last change.
- If the container is OOMKilled, raise the memory limit or fix the leak.
- If a dependency is down (database, DNS), fix that first.
