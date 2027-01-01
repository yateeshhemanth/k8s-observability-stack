# Runbooks

One file per alert in `rules/`. Each alert has a `runbook_url` annotation that
points to its file here, so the link shows up in Alertmanager and in Grafana.

| Alert | Runbook |
| --- | --- |
| NodeDiskFillingUp | [NodeDiskFillingUp.md](NodeDiskFillingUp.md) |
| NodeDiskWillFillIn24h | [NodeDiskWillFillIn24h.md](NodeDiskWillFillIn24h.md) |
| PodCrashLooping | [PodCrashLooping.md](PodCrashLooping.md) |
| PodRestartingOften | [PodRestartingOften.md](PodRestartingOften.md) |
| CertificateExpiringSoon | [CertificateExpiringSoon.md](CertificateExpiringSoon.md) |
| CertificateExpiryCritical | [CertificateExpiryCritical.md](CertificateExpiryCritical.md) |
| EtcdNoLeader | [EtcdNoLeader.md](EtcdNoLeader.md) |
| EtcdLeaderChangesHigh | [EtcdLeaderChangesHigh.md](EtcdLeaderChangesHigh.md) |
| EtcdDatabaseSizeHigh | [EtcdDatabaseSizeHigh.md](EtcdDatabaseSizeHigh.md) |
| APIServerErrorRateHigh | [APIServerErrorRateHigh.md](APIServerErrorRateHigh.md) |
| APIServerLatencyHigh | [APIServerLatencyHigh.md](APIServerLatencyHigh.md) |
| ProbeFailed | [ProbeFailed.md](ProbeFailed.md) |
| ProbeFailingLong | [ProbeFailingLong.md](ProbeFailingLong.md) |
| ProbeSSLCertExpiringSoon | [ProbeSSLCertExpiringSoon.md](ProbeSSLCertExpiringSoon.md) |
| ProbeSSLCertExpiryCritical | [ProbeSSLCertExpiryCritical.md](ProbeSSLCertExpiryCritical.md) |
| APIServerAvailabilityBurnRateFast | [APIServerAvailabilityBurnRateFast.md](APIServerAvailabilityBurnRateFast.md) |
| APIServerAvailabilityBurnRateSlow | [APIServerAvailabilityBurnRateSlow.md](APIServerAvailabilityBurnRateSlow.md) |
