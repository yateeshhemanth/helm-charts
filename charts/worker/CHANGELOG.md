# Changelog

Chart versions, newest first.

## 0.1.0

- First release: Deployment or StatefulSet for queue consumers and background workers (`workloadKind`).
- StatefulSet supports `volumeClaimTemplates`, `podManagementPolicy` and PVC retention policy.
- Headless Service, on by default.
- PDB on by default (`minAvailable: 1`).
- Optional KEDA ScaledObject. When enabled, the chart leaves `replicas` unset.
- Optional NetworkPolicy and ExternalSecret, same helpers as the app chart.
- Same security defaults as the other charts.
