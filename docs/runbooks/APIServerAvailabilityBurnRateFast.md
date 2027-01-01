# APIServerAvailabilityBurnRateFast

Severity: critical

## What it means

The API server is returning 5xx responses fast enough to use up the error budget of the 99.9% availability SLO quickly. It fires when the error ratio is above 14.4 times the budget over both 1 hour and 5 minutes, or above 6 times the budget over both 6 hours and 30 minutes.

## How to check

- Look at the error ratio: `slo:apiserver_request_errors:ratio_rate5m` and `slo:apiserver_request_errors:ratio_rate1h`.
- Break down 5xx responses by verb and resource.
- Check etcd, admission webhooks and API server logs.
- Check how much of the 30 day budget is already spent: `slo:apiserver_availability:budget_spent_30d`.

## Common fixes

- Treat it like an outage: fix the cause of the 5xx responses first.
- After recovery, note how much budget was used. If most of it is gone, avoid risky changes until the window moves on.
