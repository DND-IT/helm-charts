# app-monitors

![Version: 0.4.0](https://img.shields.io/badge/Version-0.4.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square)

Shared Datadog monitors for an application, rendered as DatadogMonitor resources

## Overview

This chart holds the shared monitors that every application should have
(layer 2). The query of each monitor is fixed in the chart. An application turns
monitors on and tunes thresholds and windows through values. The
[Datadog Operator](https://docs.datadoghq.com/containers/datadog_operator/) turns
each `DatadogMonitor` resource into a monitor in Datadog.

| layer | what | where |
| --- | --- | --- |
| 1. infra | cluster and platform namespaces | `fission-argocd/configs/cluster-tools/apps/datadog-monitoring` |
| 2. shared app | the monitors in this chart | this chart, pulled into each app chart |
| 3. app specific | monitors only one app needs | the app repo, e.g. with `datadog-resources` |

If an application needs a different query shape, write a layer 3 monitor. Do not
add a query override here.

## Monitors

| key | resource suffix | default | scope |
| --- | --- | --- | --- |
| `podRestarts` | `pod-restarts` | on | `scope.kubeNamespace` |
| `oomKilled` | `oom-killed` | on | `scope.kubeNamespace` |
| `replicasNotReady` | `replicas-not-ready` | on | `scope.kubeNamespace` |
| `crashLoopBackOff` | `crash-loop-back-off` | off | `scope.kubeNamespace` |
| `imagePullBackOff` | `image-pull-back-off` | off | `scope.kubeNamespace` |
| `cpuThrottling` | `cpu-throttling` | off | `scope.kubeNamespace` |
| `memoryOverRequest` | `memory-over-request` | off | `scope.kubeNamespace` |
| `replicasAvailableLow` | `replicas-available-low` | off | `scope.kubeNamespace` |
| `hpaMaxedOut` | `hpa-maxed-out` | off | `scope.kubeNamespace` |
| `hpaReplicasSurge` | `hpa-replicas-surge` | off | `scope.kubeNamespace` |
| `pdbNoDisruptionsAllowed` | `pdb-no-disruptions-allowed` | off | `scope.kubeNamespace` |
| `http50xErrors` | `http-50x-errors` | off | `env` + `scope.apmServices`, or `app` |
| `sqsOldestMessageAge` | `sqs-oldest-message-age` | off | `env` + `scope.sqsQueues` |
| `sqsBacklog` | `sqs-backlog` | off | `env` + `scope.sqsQueues` |
| `urlUnreachable` | `url-unreachable` | off | `env` + `scope.httpCheckInstances` |

Each resource is named `<app>-<env>-<suffix>`.

## Usage

Add the chart as a dependency of the application's umbrella chart, off by default:

```yaml
# deploy/app/Chart.yaml
dependencies:
  - name: app-monitors
    repository: https://dnd-it.github.io/helm-charts
    version: 0.4.0
    condition: app-monitors.enabled
```

```yaml
# deploy/app/values.yaml
app-monitors:
  enabled: false
  team: <team>
  app: <app>
  repository: <repository>
```

Turn it on per environment and set only what differs:

```yaml
# deploy/app/envs/prod/values.yaml
app-monitors:
  enabled: true
  env: <env>
  scope:
    kubeNamespace: <namespace>
    sqsQueues:
      - <queue-name>
  monitors:
    sqsBacklog:
      enabled: true
      critical: 100
      warning: 60
```

Monitors have only a `critical` threshold by default. Add `warning` to get one, and
`criticalRecovery` or `warningRecovery` to make a state recover at another value than it
triggers at. `onMissingData`, `requireFullWindow` and `newGroupDelay` set how the monitor is
evaluated; use them to reproduce a monitor this one replaces. None is rendered when unset.
Monitors have no priority by default. Add `priority` (1 to 5, shown as P1 to P5)
to set one. Add `severity` to a monitor to tag it `severity:<severity>`. Add `team` to a
monitor to route it to another team than the chart's `team`.

PR preview environments do not set `enabled`, so they create no monitors.

## Routing

Messages contain no `@` handles. Every monitor carries these tags, and Datadog
notification rules route on them:

- `team:<team>`, or the monitor's own `team` when it sets one
- `env:<env>`
- `service:<app>`
- `repository:<repository>`
- `managed-by:app-monitors`
- `severity:<severity>`, when the monitor sets `severity`
- each entry of `extraTags`

The render fails when `team`, `app`, `env` or `repository` is missing, or when
an enabled monitor's scope is empty.

## Adding a monitor

1. Check the metric and its tags in the Datadog metrics explorer.
2. Add a block under `monitors:` in `values.yaml` with `enabled`, `window` and
   `critical`. Do not set a default `warning`, `priority` or `severity`.
3. Add an `include "app-monitors.monitor"` call to the template file for its
   signal family (`datadogmonitor-workload.yaml`, `datadogmonitor-hpa.yaml`, `datadogmonitor-pdb.yaml`, `datadogmonitor-apm.yaml`, `datadogmonitor-sqs.yaml`, `datadogmonitor-http.yaml`), or a new file for a
   new family. Build the query with `printf` from the values, and pass the same
   value as `critical`.
4. Add the key to the table above and a test under `tests/`.
5. Turn the monitor on in `ci/all-monitors-values.yaml`. CI renders the chart
   with this file and validates every monitor against Datadog, so a monitor that
   is off there is never checked.
6. New monitors default to `enabled: false` so a chart upgrade does not create
   monitors in every app at once.

## Prerequisites

- Datadog Operator with `datadogMonitor.enabled` on the cluster the app syncs to

**Homepage:** <https://github.com/DND-IT/helm-charts>

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| DAI | <dai@tamedia.ch> |  |

## Source Code

* <https://github.com/DND-IT/helm-charts>

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| app | string | `""` | Application name. Used in resource names, the monitor title and the `service:` tag. Required. |
| env | string | `""` | Datadog environment, e.g. `prod-<team>`. Used in resource names, the monitor title and the `env:` tag. Required. |
| extraTags | list | `[]` | Extra tags added to every monitor. |
| monitors.cpuThrottling.critical | float | `0.6` |  |
| monitors.cpuThrottling.enabled | bool | `false` | Enable the CPU throttling monitor |
| monitors.cpuThrottling.window | string | `"last_15m"` |  |
| monitors.crashLoopBackOff.critical | int | `1` |  |
| monitors.crashLoopBackOff.enabled | bool | `false` | Enable the CrashLoopBackOff monitor |
| monitors.crashLoopBackOff.window | string | `"last_10m"` |  |
| monitors.hpaMaxedOut.enabled | bool | `false` | Enable the HPA at max replicas monitor |
| monitors.hpaMaxedOut.window | string | `"last_30m"` |  |
| monitors.hpaReplicasSurge.critical | int | `100` |  |
| monitors.hpaReplicasSurge.enabled | bool | `false` | Enable the HPA desired replicas surge monitor |
| monitors.hpaReplicasSurge.window | string | `"last_1d"` |  |
| monitors.http50xErrors.critical | int | `100` |  |
| monitors.http50xErrors.enabled | bool | `false` | Enable the HTTP 50x errors monitor |
| monitors.http50xErrors.window | string | `"last_2m"` |  |
| monitors.imagePullBackOff.critical | int | `1` |  |
| monitors.imagePullBackOff.enabled | bool | `false` | Enable the ImagePullBackOff monitor |
| monitors.imagePullBackOff.window | string | `"last_10m"` |  |
| monitors.memoryOverRequest.critical | int | `50` |  |
| monitors.memoryOverRequest.enabled | bool | `false` | Enable the memory above request monitor |
| monitors.memoryOverRequest.window | string | `"last_4h"` |  |
| monitors.oomKilled.critical | int | `1` |  |
| monitors.oomKilled.enabled | bool | `true` | Enable the OOMKilled monitor |
| monitors.oomKilled.window | string | `"last_10m"` |  |
| monitors.pdbNoDisruptionsAllowed.critical | int | `0` |  |
| monitors.pdbNoDisruptionsAllowed.enabled | bool | `false` | Enable the PDB allows no disruptions monitor |
| monitors.pdbNoDisruptionsAllowed.window | string | `"last_1h"` |  |
| monitors.podRestarts.critical | int | `3` |  |
| monitors.podRestarts.enabled | bool | `true` | Enable the pod restarts monitor |
| monitors.podRestarts.window | string | `"last_15m"` |  |
| monitors.replicasAvailableLow.critical | int | `20` |  |
| monitors.replicasAvailableLow.enabled | bool | `false` | Enable the available replicas low monitor |
| monitors.replicasAvailableLow.window | string | `"last_5m"` |  |
| monitors.replicasNotReady.critical | int | `1` |  |
| monitors.replicasNotReady.enabled | bool | `true` | Enable the replicas not ready monitor |
| monitors.replicasNotReady.window | string | `"last_15m"` |  |
| monitors.sqsBacklog.critical | int | `50` |  |
| monitors.sqsBacklog.enabled | bool | `false` | Enable the SQS backlog monitor |
| monitors.sqsBacklog.window | string | `"last_15m"` |  |
| monitors.sqsOldestMessageAge.critical | int | `60` |  |
| monitors.sqsOldestMessageAge.enabled | bool | `false` | Enable the SQS oldest message age monitor |
| monitors.sqsOldestMessageAge.window | string | `"last_10m"` |  |
| monitors.urlUnreachable.critical | float | `0.35` |  |
| monitors.urlUnreachable.enabled | bool | `false` | Enable the URL unreachable monitor |
| monitors.urlUnreachable.window | string | `"last_1m"` |  |
| renotifyInterval | int | `0` | Minutes between re-notifications while a monitor stays in alert. 0 disables re-notification. |
| repository | string | `""` | Repository that owns the monitors. Rendered as the `repository:` tag that notification rules route on. Required. |
| scope.apmServices | list | `[]` | APM service names the HTTP 50x errors monitor filters on. Defaults to `app` when empty. |
| scope.httpCheckInstances | list | `[]` | Datadog `instance` tags of the agent's HTTP checks the URL unreachable monitor filters on, e.g. `frontend:_24heures`. Required when it is enabled. |
| scope.kubeNamespace | string | `""` | Kubernetes namespace the workload, HPA and PDB monitors filter on. Required when any of them is enabled. |
| scope.sqsQueues | list | `[]` | SQS queue names the SQS monitors filter on. Required when any of them is enabled. |
| team | string | `""` | Owning team. Rendered as the `team:` tag that notification rules route on. Required. |

----------------------------------------------
Autogenerated from chart metadata using [helm-docs v0.4.0](https://github.com/norwoodj/helm-docs/releases/v0.4.0)
