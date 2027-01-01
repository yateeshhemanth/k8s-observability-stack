# ProbeFailingLong

Severity: critical

## What it means

A blackbox probe of a target has been failing for 15 minutes. ProbeFailed already fired for the same target after 5 minutes and is inhibited while this alert is active.

## How to check

- Same checks as ProbeFailed.
- Check whether the service is down from inside the cluster as well, for example with `kubectl run tmp --rm -it --image=curlimages/curl -- curl -v <target>`.

## Common fixes

- Restore the service or fail over to another endpoint.
- If the endpoint was removed on purpose, remove it from `probes/blackbox-probes.yaml`.
