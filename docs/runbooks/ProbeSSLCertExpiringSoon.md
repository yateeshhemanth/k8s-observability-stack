# ProbeSSLCertExpiringSoon

Severity: warning

## What it means

The TLS certificate served by a probed endpoint expires in less than 14 days, as seen by the blackbox exporter.

## How to check

- Check the certificate: `openssl s_client -connect <host>:443 -servername <host> </dev/null 2>/dev/null | openssl x509 -noout -dates -issuer`.
- If cert-manager manages it, check the Certificate as in CertificateExpiringSoon.
- If it is managed outside the cluster, check the renewal process there.

## Common fixes

- Renew the certificate and make sure the service reloads it.
- If renewal is automatic, find out why it did not happen.
