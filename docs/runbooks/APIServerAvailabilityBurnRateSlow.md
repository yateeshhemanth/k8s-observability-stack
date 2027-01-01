# APIServerAvailabilityBurnRateSlow

Severity: warning

## What it means

The API server error ratio has been above the 99.9% availability SLO for a long time, so the 30 day error budget will run out before the window ends. It fires when the error ratio is above 3 times the budget over 1 day and 2 hours, or above 1 times the budget over 3 days and 6 hours. It is inhibited while APIServerAvailabilityBurnRateFast is active.

## How to check

- Graph `slo:apiserver_request_errors:ratio_rate1d` and `slo:apiserver_availability:budget_spent_30d`.
- Look for a steady low rate of 5xx responses rather than a single spike, for example from one controller or webhook.
- Check whether a recent change lines up with the start of the errors.

## Common fixes

- Fix the source of the ongoing errors.
- If the errors come from a client that retries aggressively, fix or rate limit that client.
