# k8s-observability-stack

[![ci](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/ci.yml/badge.svg)](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/ci.yml)
[![e2e](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/e2e.yml/badge.svg)](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/e2e.yml)

Helm values, alert rules and Grafana dashboards for monitoring a small Kubernetes cluster. It runs Prometheus, Alertmanager and Grafana from [kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack), stores logs in [Loki](https://grafana.com/docs/loki/latest/), and ships pod logs with [Grafana Alloy](https://grafana.com/docs/alloy/latest/). Everything is plain values files and manifests, so it can be installed with Helm or synced with Argo CD.

This is a homelab / reference setup. I use it on a small lab cluster (RKE2 or K3s) and it is sized for that. It has not been tested at production scale, so review the retention, storage and resource settings before using it anywhere else.

## What's in here

```
.
├── helm/
│   ├── kube-prometheus-stack/values.yaml   # Prometheus, Alertmanager, Grafana, Loki datasource
│   ├── loki/values.yaml                   # Loki single binary, filesystem storage
│   ├── loki/values-s3.example.yaml        # overlay for S3-compatible storage (MinIO)
│   └── alloy/values.yaml                  # Alloy DaemonSet config that tails pod logs
├── rules/                                 # custom PrometheusRule manifests
├── tests/rules_test.yaml                  # promtool unit tests for those rules
├── dashboards/                            # two Grafana dashboards (JSON) + kustomization
├── alertmanager/alertmanager.yaml         # routing example with placeholder receivers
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

**Dashboards as ConfigMaps.** The Grafana sidecar loads ConfigMaps labelled `grafana_dashboard: "1"`. The JSON files stay readable in git, and the kustomization wraps them in ConfigMaps.

## Quickstart

You need Helm 3, kubectl, and a cluster with a default StorageClass (RKE2 and K3s ship local-path).

```bash
git clone https://github.com/yateeshhemanth/k8s-observability-stack.git
cd k8s-observability-stack
make install
```

`make install` installs the three charts into the `monitoring` namespace and applies the custom rules and dashboards.

Open Grafana:

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
kubectl -n monitoring get secret kube-prometheus-stack-grafana \
  -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

The user is `admin`. The dashboards "Namespace overview" and "Logs and errors" are loaded by the sidecar, and Loki is already added as a datasource.

To use S3/MinIO for Loki, create the buckets and the Secret described in `helm/loki/values-s3.example.yaml`, then run `make install-loki-s3`.

### Argo CD

```bash
kubectl apply -f argocd/root-app.yaml
```

The root app syncs `argocd/apps/`, which has one Application each for kube-prometheus-stack, Loki, Alloy, and the rules and dashboards. The Helm apps use multiple sources: the chart from its Helm repo, and the values from this repo. That needs Argo CD 2.6 or newer. Sync waves install the charts before Alloy and the rules, so the PrometheusRule CRDs exist before the rules are applied.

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

The certificate alerts need cert-manager. The etcd alerts need etcd metrics to be scraped (see below).

## Gotchas

- **Control plane metrics on RKE2 and K3s.** etcd metrics are only exposed outside localhost when the server runs with `etcd-expose-metrics: true` (the default is false). Without it, the etcd target stays down and the etcd alerts never fire. Check Status > Targets in Prometheus after installing.
- **Rule labels.** The values set `ruleSelectorNilUsesHelmValues: false`, so Prometheus loads PrometheusRules from any namespace without needing a `release` label. If you change that back to the chart default, custom rules need the label `release: kube-prometheus-stack`.
- **Loki PVCs are deleted with the StatefulSet.** The Loki chart sets `persistentVolumeClaimRetentionPolicy.whenDeleted: Delete` by default, so deleting the release or the StatefulSet also deletes the stored logs.
- **Filesystem storage and replicas.** Single binary with filesystem storage only works with one replica. Don't scale it up without moving to object storage.
- **Alloy positions.** The Alloy chart stores its data under `/tmp/alloy` by default, which is not persisted. After an Alloy pod restarts it can resend recent log lines, so you may see duplicates in Loki.
- **Log labels.** Alloy adds `namespace`, `pod`, `container` and `app` (from `app.kubernetes.io/name`). Don't add labels with many different values, such as request IDs; Loki creates a stream per label combination.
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

Alongside the lint and `promtool` unit tests in `ci.yml`, the [`e2e`](https://github.com/yateeshhemanth/k8s-observability-stack/actions/workflows/e2e.yml) workflow brings up a throwaway kind cluster on GitHub Actions, installs the stack with the shrunk resource/storage overlays under `ci/`, applies `rules/` and `dashboards/`, and checks:

- `node-exporter` and `kube-state-metrics` targets are `up` in Prometheus (`/api/v1/targets`)
- all five custom `PrometheusRule` groups are loaded (`/api/v1/rules`)
- Grafana Alloy ships pod logs and Loki returns streams for `namespace="monitoring"`
- Grafana lists the Loki datasource and loads both custom dashboards via the sidecar

What it does not cover: S3/MinIO object storage for Loki, Argo CD sync, real Alertmanager webhook delivery, or etcd and cert-manager metrics (not exposed in the kind cluster).

## TODO

- Add a ServiceMonitor or log pipeline dashboard for Alloy itself.
- Scrape RKE2 supervisor metrics (port 9345), including `rke2_certificate_expiration_seconds`.
- Add an Alertmanager route to a real receiver, with the secret mounted from outside git.
- Try Loki simple scalable mode with MinIO for a multi-node lab.

## License

MIT
