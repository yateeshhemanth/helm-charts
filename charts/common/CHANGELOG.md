# Changelog

Chart versions, newest first.

## 0.2.0

- Added helpers for NetworkPolicy, ExternalSecret and pod checksum annotations, shared by the app, cronjob and worker charts.
- `common.envFrom` also loads the Secret written by an ExternalSecret when `externalSecret.enabled` is true.

## 0.1.0

- First release: name, label, image, security context and env helpers.
