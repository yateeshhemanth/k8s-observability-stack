# ProbeSSLCertExpiryCritical

Severity: critical

## What it means

The TLS certificate served by a probed endpoint expires in less than 3 days. ProbeSSLCertExpiringSoon is inhibited for the same target while this alert is active.

## How to check

- Same checks as ProbeSSLCertExpiringSoon.

## Common fixes

- Renew the certificate as soon as possible.
- If automatic renewal is broken, renew manually and then fix the automation.
