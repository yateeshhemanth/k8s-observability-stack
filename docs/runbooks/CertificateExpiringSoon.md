# CertificateExpiringSoon

Severity: warning

## What it means

A cert-manager Certificate expires in less than 14 days. cert-manager normally renews Let's Encrypt certificates 30 days before they expire, so this usually means renewal has been failing for a while.

## How to check

- `kubectl -n <namespace> describe certificate <name>` and read the conditions and events.
- `kubectl -n <namespace> get certificaterequest,order,challenge` and describe the ones that are not ready.
- Check cert-manager logs: `kubectl -n cert-manager logs deploy/cert-manager`.
- For HTTP-01 challenges, check that the solver pod and its Ingress are reachable from outside.

## Common fixes

- Fix the failing challenge (DNS record, Ingress, issuer credentials).
- Force a renewal once the cause is fixed: `cmctl renew <name> -n <namespace>`.
