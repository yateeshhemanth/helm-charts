# helm-charts

[![ci](https://github.com/yateeshhemanth/helm-charts/actions/workflows/ci.yml/badge.svg)](https://github.com/yateeshhemanth/helm-charts/actions/workflows/ci.yml)

A small collection of Helm charts I use as a starting point for stateless services
and scheduled jobs on Kubernetes. The idea is that the secure settings are already
on by default, so a new service doesn't start life running as root with a writable
filesystem just because nobody got round to setting it.

| Chart | What it's for |
| --- | --- |
| [`app`](charts/app) | A Deployment for a web app or API, with Service, optional Ingress, HPA, PDB and ServiceMonitor |
| [`cronjob`](charts/cronjob) | A CronJob for scheduled batch work, with the same hardening |
| [`common`](charts/common) | Library chart with the shared helpers (names, labels, image reference, security contexts, envFrom). Not installable on its own |

## Install

```bash
helm repo add yateesh https://yateeshhemanth.github.io/helm-charts
helm repo update

helm install web yateesh/app --version 0.1.0
helm install nightly yateesh/cronjob --version 0.1.0
```

Or straight from a checkout:

```bash
git clone https://github.com/yateeshhemanth/helm-charts.git
cd helm-charts
helm dependency build charts/app
helm install web charts/app -f my-values.yaml
```

A minimal values file for your own service:

```yaml
image:
  repository: ghcr.io/example/api
  tag: "1.4.2"
containerPort: 3000
replicaCount: 2
podSecurityContext:
  runAsUser: 1000
  runAsGroup: 1000
  fsGroup: 1000
volumes:
  - name: tmp
    emptyDir: {}
volumeMounts:
  - name: tmp
    mountPath: /tmp
ingress:
  enabled: true
  className: nginx
  hosts:
    - host: api.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: api-tls
      hosts:
        - api.example.com
```

## Key values

### app

| Value | Default | Notes |
| --- | --- | --- |
| `image.repository` / `image.tag` | `nginxinc/nginx-unprivileged` / chart appVersion | `image.digest` wins over the tag, `image.registry` is prefixed when set |
| `replicaCount` | `1` | Ignored when `autoscaling.enabled` is true |
| `containerPort` | `8080` | Exposed as the `http` port, the Service targets it by name |
| `service.type` / `service.port` | `ClusterIP` / `80` | |
| `ingress.enabled` | `false` | `ingress.className`, `ingress.hosts`, `ingress.tls`, `ingress.annotations` |
| `autoscaling.enabled` | `false` | HPA v2, CPU target by default, memory target optional |
| `podDisruptionBudget.enabled` | `false` | `minAvailable` (default 1) or `maxUnavailable` |
| `serviceAccount.create` / `serviceAccount.automount` | `true` / `false` | Set `serviceAccount.name` to use an existing one |
| `configMap.create` / `configMap.data` | `false` / `{}` | Creates `<name>-config` and loads it with envFrom, pods roll when it changes |
| `envFromConfigMaps` / `envFromSecrets` | `[]` | Names of existing ConfigMaps and Secrets |
| `livenessProbe` / `readinessProbe` | enabled, HTTP GET `/` | `startupProbe` is off by default |
| `resources` | 50m CPU / 64Mi requested, 128Mi memory limit | No CPU limit on purpose, see gotchas |
| `topologySpreadConstraints` | spread by hostname, `ScheduleAnyway` | Selector is filled in automatically |
| `volumes` / `volumeMounts` | emptyDirs for `/tmp` and `/var/cache/nginx` | Needed by nginx with a read-only root filesystem |
| `serviceMonitor.enabled` | `false` | Needs the Prometheus Operator CRDs |

### cronjob

| Value | Default | Notes |
| --- | --- | --- |
| `schedule` | `"0 * * * *"` | Standard cron syntax |
| `timeZone` | `""` | e.g. `Asia/Kolkata`, needs Kubernetes 1.27+ |
| `concurrencyPolicy` | `Forbid` | Don't start a run while the previous one is still going |
| `successfulJobsHistoryLimit` / `failedJobsHistoryLimit` | `3` / `1` | |
| `job.backoffLimit` | `2` | |
| `job.ttlSecondsAfterFinished` | `3600` | Finished Jobs are cleaned up after an hour |
| `restartPolicy` | `OnFailure` | |
| `image.repository` / `image.tag` | `busybox` / `1.37` | Placeholder, point it at your job image |
| `suspend` | `false` | |

Both charts validate values against a `values.schema.json`, so a typo like
`replicaCount: "two"` or an unknown key fails at install time instead of later.

## Security defaults

Both charts render these unless you override them:

- `runAsNonRoot: true` on the pod and the container. The kubelet refuses to start
  the container if the image runs as root.
- `readOnlyRootFilesystem: true`. A compromised process can't drop files or modify
  binaries in the image.
- `allowPrivilegeEscalation: false` and all capabilities dropped.
- `seccompProfile: RuntimeDefault`, so the default syscall filter applies.
- `automountServiceAccountToken: false`. Most apps and jobs never call the
  Kubernetes API, and a mounted token is useful to an attacker.

These line up with the Kubernetes Pod Security Standards "restricted" profile.
The defaults are merged with whatever you put in `podSecurityContext` and
`securityContext`, and your values win, so you can loosen one setting without
losing the rest.

The chart never creates Secrets. Pass the name of a Secret you manage (External
Secrets, Sealed Secrets, or plain `kubectl create secret`) in `envFromSecrets`.

## How this is tested

GitHub Actions runs on every push and pull request:

- `ct lint` (chart-testing) checks Chart.yaml, maintainers aside, runs yamllint
  and `helm lint`, including with each `ci/*-values.yaml` file.
- helm-unittest checks the rendered manifests: security defaults, probes, HPA
  dropping `spec.replicas`, Ingress class and TLS, PDB modes, envFrom wiring and
  the image reference logic.
- `helm template` output for the defaults and the CI values (with Ingress, HPA,
  PDB and ServiceMonitor on) is validated with kubeconform in strict mode, using
  the Datree CRD catalog for the ServiceMonitor.
- `ct install` creates a kind cluster and installs each chart with its CI values,
  then upgrades it. After that the workflow curls the app Service and waits for
  the CronJob (scheduled every minute in CI) to finish a run.

What isn't covered: Ingress traffic (no ingress controller is installed in kind,
only the Ingress object is created), HPA scaling (no metrics-server), and
ServiceMonitor scraping (no Prometheus Operator). Charts are tested on the
Kubernetes version that the kind action ships with.

## Gotchas

- **Read-only root filesystem.** If your image writes anywhere, it fails with
  "read-only file system". Add an emptyDir for that path under `volumes` /
  `volumeMounts`. The defaults mount `/tmp` and `/var/cache/nginx` because that's
  what nginx-unprivileged needs.
- **runAsNonRoot without a numeric user.** If the image sets its user by name
  rather than UID, the kubelet can't verify it's non-root and refuses to start
  it. Set `podSecurityContext.runAsUser`.
- **Library dependency.** `common` is pulled in with `file://../common`. That's
  fine from a checkout and chart-releaser packages it into the chart archive, but
  if you vendor the charts somewhere else, keep the directory layout.
- **No CPU limit** in the app defaults. CPU limits cause throttling that shows up
  as latency, so only memory is limited. Add one if your policy requires it.
- **PDB with one replica.** `minAvailable: 1` on a single replica blocks node
  drains. Run at least two replicas before turning the PDB on.
- **CronJob time zone.** `timeZone` needs Kubernetes 1.27 or newer.

## TODO

- Add a NetworkPolicy option (default deny ingress except from the ingress controller).
- Optional PodMonitor as an alternative to ServiceMonitor.
- Sign chart packages with provenance files.
- Add an example values file per chart for a real app instead of nginx.

## License

[MIT](LICENSE)
