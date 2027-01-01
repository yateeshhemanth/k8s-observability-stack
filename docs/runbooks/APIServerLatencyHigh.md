# APIServerLatencyHigh

Severity: warning

## What it means

The 99th percentile latency of one request verb on the API server has been above 1 second for 10 minutes. WATCH and CONNECT are excluded because they are long-running by design.

## How to check

- See which verb and resource: `histogram_quantile(0.99, sum by (le, verb, resource) (rate(apiserver_request_duration_seconds_bucket{verb!~"WATCH|CONNECT"}[5m])))`.
- Check etcd latency and API server CPU.
- Check for LIST requests on large resources.

## Common fixes

- Fix slow etcd or resource pressure on the servers.
- Reduce expensive LIST calls from controllers or scripts, and use pagination or watches.
