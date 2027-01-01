# APIServerErrorRateHigh

Severity: warning

## What it means

More than 5% of API server requests returned a 5xx response over the last 5 minutes, for 10 minutes.

## How to check

- Break down by code and verb: `sum by (code, verb, resource) (rate(apiserver_request_total{code=~"5.."}[5m]))`.
- Check API server logs for errors and timeouts.
- Check etcd health, since etcd problems often show up as API server 5xx responses.
- Check admission webhooks: a failing webhook can make requests fail.

## Common fixes

- Fix the failing dependency (etcd, webhook, aggregated API).
- If one client sends bad or very heavy requests, find it in the audit logs.
