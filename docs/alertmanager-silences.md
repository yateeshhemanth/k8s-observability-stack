# Alertmanager silences

A silence stops notifications for alerts that match a set of matchers, for a
fixed time. Use one during planned work, such as a node upgrade, a disk cleanup
or a certificate change, so the alerts that the work causes don't get sent.

Silences are not stored in git. They live in Alertmanager, and on a single
replica they are kept in its data volume. Recreating the Alertmanager PVC
removes them.

## Before silencing

- Prefer fixing the cause, or an inhibition rule if one alert always makes
  another one redundant. The inhibition rules are in
  `alertmanager/alertmanager.yaml`.
- Keep silences short. Set an end time instead of leaving one open for weeks.
- Match as narrowly as possible, for example one node or one namespace.

## With amtool

Port-forward Alertmanager first:

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-alertmanager 9093:9093
export ALERTMANAGER_URL=http://127.0.0.1:9093
```

Silence disk alerts on one node for 2 hours during a cleanup:

```bash
amtool silence add alertname=~"NodeDisk.*" instance="node1:9100" \
  --duration=2h --comment="disk cleanup on node1"
```

Silence all warnings in one namespace until a given time:

```bash
amtool silence add severity=warning namespace=apps \
  --end="2027-01-02 18:00" --comment="planned maintenance in apps"
```

List and remove silences:

```bash
amtool silence query
amtool silence expire <silence-id>
```

## In the Alertmanager UI

Open `http://127.0.0.1:9093/#/silences`, choose **New Silence**, add the
matchers, set the duration and a comment, and create it. The comment should say
why the silence exists, so the next person knows whether it is still needed.

## Checking

After the work is done, run `amtool silence query` and expire silences that are
no longer needed. An alert that is silenced still shows as firing in Prometheus.
