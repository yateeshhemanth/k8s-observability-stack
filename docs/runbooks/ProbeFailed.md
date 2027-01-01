# ProbeFailed

Severity: warning

## What it means

A blackbox probe (HTTP, TCP or ICMP) of a target has been failing for 5 minutes. `probe_success` is 0 for that target.

## How to check

- Open the Blackbox uptime dashboard and see which targets are down.
- Check the probe result directly: `curl 'http://<blackbox-exporter>:9115/probe?module=http_2xx&target=<target>&debug=true'`.
- Look at `probe_http_status_code`, `probe_dns_lookup_time_seconds` and `probe_ssl_earliest_cert_expiry` for the target.
- If only one target fails, the problem is likely with that target. If all targets fail, check the exporter, DNS or outbound network.

## Common fixes

- Fix the target service, its DNS record or its certificate.
- If the target is fine and the probe is wrong, check the module in `helm/blackbox-exporter/values.yaml` (for example redirects or expected status codes).
