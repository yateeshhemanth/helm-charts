# Changelog

Chart versions, newest first.

## 0.2.0

- Added an optional NetworkPolicy. Ingress is denied by default, then allowed from pods in the same namespace and from the ingress controller namespace (`ingress-nginx` by default). Egress can be restricted too, with DNS allowed.
- Added an optional Gateway API HTTPRoute as an alternative to Ingress. Enabling both fails the render.
- Added an optional ExternalSecret (external-secrets.io/v1beta1). The Secret it writes is loaded with envFrom, and pods roll when the ExternalSecret spec changes.
- Added `extraVolumes` and `extraVolumeMounts`, appended after `volumes` and `volumeMounts`.
- Added `initContainers` and `sidecars`, passed through as written.
- Uses common 0.2.0.

## 0.1.0

- First release: hardened Deployment with Service, optional Ingress, HPA, PDB and ServiceMonitor.
