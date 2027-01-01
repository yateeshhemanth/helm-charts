# Changelog

Chart versions, newest first.

## 0.2.0

- Added an optional NetworkPolicy for the job pods. All ingress is denied by default. Egress can be restricted, with DNS allowed.
- Added an optional ExternalSecret (external-secrets.io/v1beta1). The Secret it writes is loaded with envFrom.
- Job pods now get a `checksum/config` annotation when the chart creates the ConfigMap, and a `checksum/external-secret` annotation when the ExternalSecret is enabled.
- Uses common 0.2.0.

## 0.1.0

- First release: hardened CronJob with ServiceAccount, ConfigMap/Secret refs and history limits.
