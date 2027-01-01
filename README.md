# helm-charts

[![ci](https://github.com/yateeshhemanth/helm-charts/actions/workflows/ci.yml/badge.svg)](https://github.com/yateeshhemanth/helm-charts/actions/workflows/ci.yml)

A small collection of Helm charts I use as a starting point for services, workers
and scheduled jobs on Kubernetes. The idea is that the secure settings are already
on by default, so a new workload doesn't start life running as root with a writable
filesystem just because nobody got round to setting it.

| Chart | What it's for |
| --- | --- |
| [`app`](charts/app) | A Deployment for a web app or API, with Service, optional Ingress or Gateway API HTTPRoute, HPA, PDB, ServiceMonitor, NetworkPolicy and ExternalSecret |
| [`worker`](charts/worker) | A Deployment or StatefulSet for queue consumers and background workers, with a headless Service, PDB and optional KEDA ScaledObject |
| [`cronjob`](charts/cronjob) | A CronJob for scheduled batch work, with the same hardening, plus optional NetworkPolicy and ExternalSecret |
| [`common`](charts/common) | Library chart with the shared helpers (names, labels, image reference, security contexts, envFrom, NetworkPolicy, ExternalSecret). Not installable on its own |

Each chart has a [changelog](charts/app/CHANGELOG.md) ([worker](charts/worker/CHANGELOG.md), [cronjob](charts/cronjob/CHANGELOG.md), [common](charts/common/CHANGELOG.md)).

## Install

```bash
helm repo add yateesh https://yateeshhemanth.github.io/helm-charts
helm repo update

helm install web yateesh/app --version 0.2.0
helm install consumer yateesh/worker --version 0.1.0
helm install nightly yateesh/cronjob --version 0.2.0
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
| `httpRoute.enabled` | `false` | Gateway API route. `parentRefs` (default gateway name `gateway`), `hostnames`, `rules`. Empty `rules` sends `/` to the Service. Can't be on together with Ingress |
| `networkPolicy.enabled` | `false` | Denies ingress, then allows same-namespace pods and the ingress controller namespace |
| `networkPolicy.ingress.allowSameNamespace` | `true` | |
| `networkPolicy.ingress.allowIngressController` | `true` | |
| `networkPolicy.ingress.ingressControllerNamespace` | `ingress-nginx` | Matched by the `kubernetes.io/metadata.name` namespace label |
| `networkPolicy.ingress.ingressControllerNamespaceLabels` | `{}` | Replaces the namespace name match when set |
| `networkPolicy.ingress.ingressControllerPodLabels` | `{}` | Optional pod selector for the controller |
| `networkPolicy.ingress.extraRules` | `[]` | Extra ingress rules, written as in the NetworkPolicy spec |
| `networkPolicy.egress.enabled` | `false` | When true, egress is limited to DNS (kube-system, port 53) plus `extraRules` |
| `externalSecret.enabled` | `false` | Creates an ExternalSecret. Needs the external-secrets operator and an existing SecretStore |
| `externalSecret.secretStoreRef.name` / `.kind` | `""` / `SecretStore` | `kind` can be `ClusterSecretStore` |
| `externalSecret.target.name` | `<fullname>-secrets` | The Secret the operator writes. It is added to envFrom |
| `externalSecret.data` / `dataFrom` | `[]` | At least one entry is required |
| `extraVolumes` / `extraVolumeMounts` | `[]` | Appended after `volumes` / `volumeMounts` |
| `initContainers` / `sidecars` | `[]` | Passed through as written. Security defaults are not applied to them |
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

Example with a NetworkPolicy and an ExternalSecret:

```yaml
networkPolicy:
  enabled: true
  ingress:
    ingressControllerNamespace: ingress-nginx
externalSecret:
  enabled: true
  secretStoreRef:
    name: vault
    kind: ClusterSecretStore
  dataFrom:
    - extract:
        key: prod/api
```

Example with a Gateway API route instead of Ingress:

```yaml
httpRoute:
  enabled: true
  parentRefs:
    - name: public
      namespace: gateway-system
  hostnames:
    - api.example.com
```

### worker

| Value | Default | Notes |
| --- | --- | --- |
| `workloadKind` | `Deployment` | `Deployment` or `StatefulSet` |
| `replicaCount` | `1` | Left out when `keda.enabled` is true |
| `image.repository` / `image.tag` | `busybox` / `1.37` | Placeholder that logs a heartbeat. Point it at your worker image |
| `statefulSet.volumeClaimTemplates` | `[]` | Only for StatefulSet. Mount a claim with `extraVolumeMounts` using the template name |
| `statefulSet.podManagementPolicy` | `OrderedReady` | |
| `statefulSet.persistentVolumeClaimRetentionPolicy` | `{}` | e.g. `whenDeleted: Retain`, needs Kubernetes 1.27+ |
| `headlessService.enabled` | `true` | `clusterIP: None`, named `<fullname>-headless`. Optional `ports` |
| `podDisruptionBudget.enabled` | `true` | `minAvailable: 1` by default, or set `maxUnavailable` |
| `keda.enabled` | `false` | Creates a ScaledObject. Needs the KEDA CRDs |
| `keda.minReplicaCount` / `maxReplicaCount` | `0` / `10` | |
| `keda.triggers` | `[]` | At least one trigger is required when KEDA is enabled. Metadata values must be strings |
| `livenessProbe` / `readinessProbe` | disabled | Workers often have no HTTP endpoint |
| `networkPolicy.enabled` | `false` | Allows only pods in the same namespace by default |
| `externalSecret.enabled` | `false` | Same as in the app chart |
| `terminationGracePeriodSeconds` | `60` | Gives a consumer time to finish the message it is working on |

Example StatefulSet with a volume per replica:

```yaml
workloadKind: StatefulSet
replicaCount: 2
statefulSet:
  volumeClaimTemplates:
    - metadata:
        name: data
      spec:
        accessModes: ["ReadWriteOnce"]
        resources:
          requests:
            storage: 5Gi
extraVolumeMounts:
  - name: data
    mountPath: /data
```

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
| `networkPolicy.enabled` | `false` | Denies all ingress to the job pods. `egress.enabled` limits egress to DNS plus `extraRules` |
| `externalSecret.enabled` | `false` | Same as in the app chart |

All charts validate values against a `values.schema.json`, so a typo like
`replicaCount: "two"` or an unknown key inside a known block fails at install
time instead of later.

## Security defaults

All three workload charts render these unless you override them:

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

The charts never put secret values in a Secret themselves. Pass the name of a
Secret you manage in `envFromSecrets`, or turn on `externalSecret` and let the
external-secrets operator create it from your secret store.

## How this is tested

GitHub Actions runs on every push and pull request:

- `ct lint` (chart-testing) checks Chart.yaml, maintainers aside, runs yamllint
  and `helm lint`, including with each `ci/*-values.yaml` file.
- helm-unittest checks the rendered manifests: security defaults, probes, HPA
  dropping `spec.replicas`, Ingress class and TLS, PDB modes, envFrom wiring,
  the image reference logic, and the NetworkPolicy, HTTPRoute, ExternalSecret,
  extra volume, init container and sidecar options. For the worker chart it
  checks the Deployment/StatefulSet switch, volumeClaimTemplates, the headless
  Service, the PDB and the KEDA ScaledObject.
- `helm template` output is validated with kubeconform in strict mode, using
  the Datree CRD catalog for ServiceMonitor, HTTPRoute, ExternalSecret and
  ScaledObject. This includes renders with those options turned on.
- `ct install` creates a kind cluster and installs each chart with its CI values,
  then upgrades it. The app chart has a third scenario with the NetworkPolicy,
  an extra volume, an init container and a sidecar. The cronjob chart has a
  second scenario with a NetworkPolicy, and the worker chart has a StatefulSet
  scenario with a PVC per replica. After that the workflow curls the app
  Service, waits for the CronJob (scheduled every minute in CI) to finish a run,
  and checks that the worker Deployment and StatefulSet are ready and the
  StatefulSet PVCs are bound.

What isn't covered: Ingress traffic (no ingress controller is installed in kind,
only the Ingress object is created), HPA scaling (no metrics-server), and
ServiceMonitor scraping (no Prometheus Operator). HTTPRoute, ExternalSecret and
the KEDA ScaledObject are rendered and schema-checked but not installed, because
kind here has none of those CRDs or controllers. NetworkPolicy objects are
created, but kind's default CNI doesn't enforce them, so the rules themselves
aren't tested. Charts are tested on the Kubernetes version that the kind action
ships with.

## Gotchas

- **Read-only root filesystem.** If your image writes anywhere, it fails with
  "read-only file system". Add an emptyDir for that path under `volumes` /
  `volumeMounts`, or use `extraVolumes`. The defaults mount `/tmp` and
  `/var/cache/nginx` because that's what nginx-unprivileged needs.
- **runAsNonRoot without a numeric user.** If the image sets its user by name
  rather than UID, the kubelet can't verify it's non-root and refuses to start
  it. Set `podSecurityContext.runAsUser`.
- **Library dependency.** `common` is pulled in with `file://../common`. That's
  fine from a checkout and chart-releaser packages it into the chart archive, but
  if you vendor the charts somewhere else, keep the directory layout.
- **No CPU limit** in the app defaults. CPU limits cause throttling that shows up
  as latency, so only memory is limited. Add one if your policy requires it.
- **PDB with one replica.** `minAvailable: 1` on a single replica blocks node
  drains. The worker chart turns the PDB on by default, so set
  `podDisruptionBudget.enabled: false` if you run a single replica there.
- **NetworkPolicy and probes.** Kubelet probes come from the node, not from a
  pod, so an ingress policy doesn't block them. Traffic from a metrics scraper
  in another namespace does get blocked unless you add an `extraRules` entry.
- **ExternalSecret and missing stores.** If the SecretStore doesn't exist, the
  operator never creates the Secret and pods stay in `CreateContainerConfigError`.
- **CronJob time zone.** `timeZone` needs Kubernetes 1.27 or newer.

## TODO

- Optional PodMonitor as an alternative to ServiceMonitor.
- Sign chart packages with provenance files.
- Add an example values file per chart for a real app instead of nginx.
- Install the Gateway API, external-secrets and KEDA CRDs in CI so those objects are installed too.

## License

[MIT](LICENSE)
