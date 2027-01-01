# PodRestartingOften

Severity: warning

## What it means

A container restarted more than 5 times in the last hour. Unlike PodCrashLooping, this also catches containers that restart without staying in CrashLoopBackOff, for example because a liveness probe keeps failing.

## How to check

- `kubectl -n <namespace> describe pod <pod>` and look at the restart count, last state and probe failures.
- `kubectl -n <namespace> logs <pod> -c <container> --previous`.
- Check liveness probe settings: a probe with a short timeout can restart a slow but healthy container.

## Common fixes

- Fix the crash, as for PodCrashLooping.
- If probes are the cause, adjust the probe timeout, period or initial delay.
- Check node pressure: `kubectl describe node <node>` for memory or disk pressure evictions.
