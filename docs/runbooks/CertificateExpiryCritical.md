# CertificateExpiryCritical

Severity: critical

## What it means

A cert-manager Certificate expires in less than 3 days. If it is not renewed, clients will start getting TLS errors.

## How to check

- Same checks as CertificateExpiringSoon.
- Check whether the certificate is still the one being served: `openssl s_client -connect <host>:443 -servername <host> </dev/null 2>/dev/null | openssl x509 -noout -dates`.

## Common fixes

- Fix renewal as for CertificateExpiringSoon.
- If renewal cannot be fixed in time, issue the certificate another way and replace the Secret, then fix cert-manager afterwards.
