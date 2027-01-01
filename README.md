# k8s-observability-stack

[![ci](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/ci.yml/badge.svg)](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/ci.yml)
[![e2e](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/e2e.yml/badge.svg)](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/e2e.yml)

Helm values, alert rules and Grafana dashboards for monitoring a small Kubernetes cluster. It runs Prometheus, Alertmanager and Grafana from [kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack), stores logs in [Loki](https://grafana.com/docs/loki/latest/), and ships pod logs with [Grafana Alloy](https://grafana.com/docs/alloy/latest/). It also stores traces in [Grafana Tempo](https://grafana.com/docs/tempo/latest/), which apps reach through Alloy over OTLP, and checks HTTP, TCP and ICMP endpoints with the [Blackbox Exporter](https://github.com/prometheus/blackbox_exporter). Everything is plain values files and manifests, so it can be installed with Helm or synced with Argo CD.

This is a homelab / reference setup. I use it on a small lab cluster (RKE2 or K3s) and it is sized for that. It has not been tested at production scale, so review the retention, storage and resource settings before using it anywhere else.

## What's in here

```
.
├── helm/
│   ├── kube-prometheus-stack/values.yaml   # Prometheus, Alertmanager, Grafana, Loki and Tempo datasources
│   ├── loki/values.yaml                   # Loki single binary, filesystem storage
│   ├── loki/values-s3.example.yaml        # overlay for S3-compatible storage (MinIO)
│   ├── alloy/values.yaml                  # Alloy DaemonSet: pod logs to Loki, OTLP traces to Tempo
│   ├── tempo/values.yaml                  # Tempo single binary, local storage
│   └── blackbox-exporter/values.yaml      # Blackbox exporter modules for HTTP, TCP and ICMP
├── rules/                                 # custom PrometheusRule manifests, including SLO rules
├── probes/                                # Probe resources for the blackbox exporter
├── tracing/telemetrygen-job.yaml          # Job that sends test traces through Alloy
├── tests/rules_test.yaml                  # promtool unit tests for those rules
├── dashboards/                            # three Grafana dashboards (JSON) + kustomization
├── alertmanager/alertmanager.yaml         # routing example with placeholder receivers
├── docs/
│   ├── runbooks/                          # one runbook per alert
│   └── alertmanager-silences.md           # how to silence alerts during planned work
├── argocd/
│   ├── root-app.yaml                      # app-of-apps
│   └── apps/                              # one Application per component
├── scripts/extract-rules.py               # turns PrometheusRules into rule files for promtool
├── Makefile
└── .github/workflows/ci.yml
```

## Choices

**kube-prometheus-stack instead of separate charts.** It installs the Prometheus Operator, Prometheus, Alertmanager, Grafana, kube-state-metrics and node-exporter together, with the default recording and alerting rules already wired up. The custom rules in `rules/` only add things those defaults don't cover the way I want.

**Retention.** Prometheus keeps 15 days, capped at 8GB on a 10Gi volume. The size cap matters more than the time: if the TSDB fills the volume, Prometheus fails writes and can get stuck on startup during WAL replay. `retentionSize` makes it drop old blocks before that happens. Loki keeps logs for 7 days. Logs take much more space than metrics, and on a lab cluster I rarely look at logs older than a few days. Both are easy to change in the values files.

**Loki single binary with filesystem storage.** For a few GB of logs a day, one Loki pod writing to a PVC is the least to run and debug. The downside is that the logs live on one volume on one node. If you want them on object storage, `helm/loki/values-s3.example.yaml` switches to an S3-compatible endpoint such as MinIO. The access keys come from a Secret as environment variables, so they are not in git.

**Alloy instead of Promtail.** Grafana has deprecated Promtail, and Alloy is where its development went. Alloy also reads pod logs through the Kubernetes API (`loki.source.kubernetes`), so it doesn't need hostPath mounts of `/var/log/pods`. That helps on clusters with a restricted Pod Security profile. The cost is extra load on the API server compared with reading log files from the node, which is fine at lab size.

**Traces go through Alloy.** Applications send OTLP to `alloy.monitoring.svc.cluster.local` on port 4317 (gRPC) or 4318 (HTTP), and Alloy batches the spans and forwards them to Tempo. Apps only need one collector address, and sampling or dropping attributes can be added in Alloy later without changing Tempo. The downside is that traces depend on Alloy being up. Tempo runs as a single binary with local storage on a PVC and keeps traces for 3 days. The Tempo datasource in Grafana links a span to Loki by searching the logs for the trace ID, which only works if the application writes the trace ID into its log lines.

**Blackbox probes as Probe resources.** The probes are `Probe` custom resources in `probes/`, so adding a target is a manifest change and the Prometheus Operator creates the scrape config. The targets use example.com as a placeholder, plus Grafana, Loki, Prometheus and Tempo inside the cluster so there is always something that should be up. ICMP uses unprivileged ping sockets, enabled by setting `net.ipv4.ping_group_range` on the pod, so the exporter keeps all capabilities dropped.

**Dashboards as ConfigMaps.** The Grafana sidecar loads ConfigMaps labelled `grafana_dashboard: "1"`. The JSON files stay readable in git, and the kustomization wraps them in ConfigMaps.

## Quickstart

You need Helm 3, kubectl, and a cluster with a default StorageClass (RKE2 and K3s ship local-path).

```bash
git clone https://github.com/yateeshhemanth/k8s-observability-stack.git
cd k8s-observability-stack
make install
```

`make install` installs the five charts into the `monitoring` namespace and applies the custom rules, probes and dashboards.

To check tracing, send a few test traces and look for them in Grafana (Explore, Tempo datasource, search for the service `telemetrygen`):

```bash
make traces
```

Open Grafana:

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
kubectl -n monitoring get secret kube-prometheus-stack-grafana \
  -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

The user is `admin`. The dashboards "Namespace overview", "Logs and errors" and "Blackbox uptime" are loaded by the sidecar, and Loki and Tempo are already added as datasources.

To use S3/MinIO for Loki, create the buckets and the Secret described in `helm/loki/values-s3.example.yaml`, then run `make install-loki-s3`.

### Argo CD

```bash
kubectl apply -f argocd/root-app.yaml
```

The root app syncs `argocd/apps/`, which has one Application each for kube-prometheus-stack, Loki, Alloy, Tempo, the blackbox exporter, and the rules, dashboards and probes. The Helm apps use multiple sources: the chart from its Helm repo, and the values from this repo. That needs Argo CD 2.6 or newer. Sync waves install the charts before Alloy and the rules, so the PrometheusRule CRDs exist before the rules are applied.

## Alert rules

| Alert | Fires when |
| --- | --- |
| NodeDiskFillingUp | a filesystem has less than 20% free for 15 minutes |
| NodeDiskWillFillIn24h | free space is under 40% and the 6 hour trend reaches zero within 24 hours |
| PodCrashLooping | a container has been in CrashLoopBackOff for 10 minutes |
| PodRestartingOften | a container restarted more than 5 times in an hour |
| CertificateExpiringSoon / CertificateExpiryCritical | a cert-manager Certificate expires in less than 14 days / 3 days |
| EtcdNoLeader | an etcd member reports no leader for 1 minute |
| EtcdLeaderChangesHigh | more than 3 leader changes in 15 minutes |
| EtcdDatabaseSizeHigh | etcd DB size is over 80% of its quota |
| APIServerErrorRateHigh | more than 5% of API requests return 5xx for 10 minutes |
| APIServerLatencyHigh | p99 latency of non-WATCH requests is over 1s for 10 minutes |
| ProbeFailed | a blackbox probe has been failing for 5 minutes |
| ProbeFailingLong | a blackbox probe has been failing for 15 minutes |
| ProbeSSLCertExpiringSoon / ProbeSSLCertExpiryCritical | the TLS certificate seen by a probe expires in less than 14 days / 3 days |
| APIServerAvailabilityBurnRateFast | API server 5xx ratio burns the 99.9% SLO budget at 14.4x (1h and 5m) or 6x (6h and 30m) |
| APIServerAvailabilityBurnRateSlow | API server 5xx ratio burns the 99.9% SLO budget at 3x (1d and 2h) or 1x (3d and 6h) |

The certificate alerts need cert-manager. The etcd alerts need etcd metrics to be scraped (see below).

Every alert has a `runbook_url` annotation pointing at its runbook in [`docs/runbooks/`](docs/runbooks/README.md).

### SLO

The SLO rules treat the API server as available when a request does not return a 5xx response, with a target of 99.9% over 30 days. The recording rules store the 5xx ratio for 5m, 30m, 1h, 2h, 6h, 1d, 3d and 30d, plus `slo:apiserver_availability:budget_spent_30d`, the share of the error budget used in the last 30 days. The two alerts use the multi-window, multi-burn-rate method from the SRE workbook: each one needs both a long window and a short window to be over the threshold, so it fires only while the errors are still happening and clears soon after they stop. The fast alert is critical and the slow one is a warning.

The same pattern works for an ingress controller. Replace `apiserver_request_total` with the ingress request metric, for example `nginx_ingress_controller_requests`, and count 5xx responses as errors.

## Gotchas

- **Control plane metrics on RKE2 and K3s.** etcd metrics are only exposed outside localhost when the server runs with `etcd-expose-metrics: true` (the default is false). Without it, the etcd target stays down and the etcd alerts never fire. Check Status > Targets in Prometheus after installing.
- **Rule labels.** The values set `ruleSelectorNilUsesHelmValues: false`, so Prometheus loads PrometheusRules from any namespace without needing a `release` label. If you change that back to the chart default, custom rules need the label `release: kube-prometheus-stack`. The same applies to the `Probe` resources in `probes/`: the values also set `probeSelectorNilUsesHelmValues: false`, otherwise Prometheus ignores Probes without that label and no `probe_success` series appear.
- **Loki PVCs are deleted with the StatefulSet.** The Loki chart sets `persistentVolumeClaimRetentionPolicy.whenDeleted: Delete` by default, so deleting the release or the StatefulSet also deletes the stored logs.
- **Filesystem storage and replicas.** Single binary with filesystem storage only works with one replica. Don't scale it up without moving to object storage.
- **Alloy positions.** The Alloy chart stores its data under `/tmp/alloy` by default, which is not persisted. After an Alloy pod restarts it can resend recent log lines, so you may see duplicates in Loki.
- **Log labels.** Alloy adds `namespace`, `pod`, `container` and `app` (from `app.kubernetes.io/name`). Don't add labels with many different values, such as request IDs; Loki creates a stream per label combination.
- **Trace to logs needs trace IDs in logs.** The link from a Tempo span to Loki searches for the trace ID in the log line. Applications that don't log trace IDs will show no logs for a span.
- **Tempo search needs recent data.** Tempo keeps traces in memory for a while before writing a block. A trace sent a few seconds ago can usually be found, but allow a short delay before searching.
- **ICMP probes.** If the node kernel or runtime does not allow the `net.ipv4.ping_group_range` sysctl, the ICMP probe fails while HTTP and TCP probes still work.
- **Some probes can fail while the target is fine.** In the e2e run on kind, the HTTPS probes of example.com and the in-cluster HTTP and TCP probes succeeded, but the TCP TLS probe of `example.com:443`, the ICMP probe and the HTTP probe of the Loki gateway `/ready` endpoint reported failure. Check a failing probe with the exporter's debug output before treating it as an outage.
- **External probes need outbound access.** The example.com probes need DNS and outbound HTTP/HTTPS from the cluster. Without it they show as failing.
- **Inhibition rules.** Alertmanager hides the warning of a pair when the critical alert for the same thing is firing, for example ProbeFailed while ProbeFailingLong is active. Silences are described in [`docs/alertmanager-silences.md`](docs/alertmanager-silences.md).
- **Alertmanager receivers are placeholders.** They point at `alerts.example.com`, so alerts are visible in Alertmanager and Grafana but are not delivered anywhere until you set a real receiver.

## Checks

CI runs the same targets as `make check`:

```bash
make lint        # yamllint, helm template for each chart, amtool check-config, kubeconform
make test-rules  # promtool check rules and promtool test rules
make dashboards  # checks the dashboard JSON parses
```

`make lint` needs `kustomize` on the PATH, and the promtool targets need `promtool` (from the Prometheus release tarball).

## How this is tested

Alongside the lint and `promtool` unit tests in `ci.yml`, the [`e2e`](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/e2e.yml) workflow brings up a throwaway kind cluster on GitHub Actions, installs the stack with the shrunk resource/storage overlays under `ci/`, applies `rules/`, `probes/` and `dashboards/`, and checks:

- `node-exporter` and `kube-state-metrics` targets are `up` in Prometheus (`/api/v1/targets`)
- all five original custom `PrometheusRule` groups are loaded (`/api/v1/rules`)
- Grafana Alloy ships pod logs and Loki returns streams for `namespace="monitoring"`
- Grafana lists the Loki datasource and loads both custom dashboards via the sidecar
- the telemetrygen Job sends traces over OTLP to Alloy, and the Tempo search API returns traces for `service.name = "telemetrygen"`, which are then fetched by trace ID
- `probe_success` is present in Prometheus and the internal TCP probes succeed
- the blackbox rule group and both SLO rule groups (recording and alerts) are loaded
- Grafana lists the Tempo datasource with trace-to-logs pointing at Loki, and loads the Blackbox uptime dashboard

The `promtool` unit tests cover the probe failure and certificate alerts and the SLO burn rate alerts, including a case with 5% errors, a case within the error budget, and a short burst that recovers.

What it does not cover: S3/MinIO object storage for Loki or Tempo, Argo CD sync, real Alertmanager webhook delivery, traces from a real instrumented application, trace-to-logs links in the Grafana UI, ICMP probes, or etcd and cert-manager metrics (not exposed in the kind cluster). The SLO alerts are checked with unit tests, not by making the API server return errors.

## TODO

- Add a ServiceMonitor or log pipeline dashboard for Alloy itself.
- Scrape RKE2 supervisor metrics (port 9345), including `rke2_certificate_expiration_seconds`.
- Add an Alertmanager route to a real receiver, with the secret mounted from outside git.
- Try Loki simple scalable mode with MinIO for a multi-node lab.

## License

MIT
