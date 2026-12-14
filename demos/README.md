# Lecture demos (rke2 on two EC2 nodes)

Self-contained manifests, scripts and a runbook for the hands-on parts of the
Kubernetes Security lecture. Target: an existing rke2 cluster with one server
and one agent (see `cluster/README.md`).

## Quick start

```bash
cd demos
./scripts/preflight.sh          # cluster, CNI, ingress, cert-manager, labels
./cluster/node-labels.sh        # demo=infra / demo=app
kubectl apply -f manifests/00-namespaces.yaml
kubectl apply -f manifests/stage0/app-pod.yaml
```

Then follow `RUNBOOK.md` in slide order. `make help` lists the shortcuts.

## What is covered

Stage 0/0b, token anatomy, RBAC, Secrets + etcd, namespace escape,
securityContext, Pod Security Admission, NetworkPolicy, Ingress + Let's
Encrypt.

Not included (spoken only in this pass, see the appendix in `RUNBOOK.md`):
Kyverno, API audit logging, Falco, image scanning/signing, Linkerd mTLS,
encryption at rest.

## Image strategy

The slides use fictional `wiesnly/*` images. The demos substitute public
images and keep the slide commands:

| Slide name | Demo image | Notes |
|---|---|---|
| `wiesnly/reservierung:latest` | `nginx:1.27-alpine` | starts with `apk add curl`, so `curl` works inside |
| `payment`, `zelte` | `nginx:1.27-alpine` | plain HTTP responder on :80 |
| netpol clients | `curlimages/curl:8.10.1` | `curl` is the entrypoint |
| escape pod | `nicolaka/netshoot:latest` | `nsenter`, full `ps`, `curl` |
| non-root demo | `nginx`, `nginxinc/nginx-unprivileged` | exactly as the slide |

If a pod has no egress to Alpine's package mirror, `curl` may be missing; run
`apk add --no-cache curl` once inside the pod.

## Layout

```
cluster/README.md          rke2 prerequisites, ingress, cert-manager, nip.io, SG
cluster/node-labels.sh     demo=infra / demo=app
manifests/00-namespaces.yaml
manifests/stage0/          app Pod, NodePort, token-hygiene SA+Pod
manifests/stage0b/         reservierung/payment/zelte Deployments, escape Pod
manifests/secrets/         db Secret, peek Pod, etcd fallback namespace/pod
manifests/rbac/            secret-reader ClusterRole, illustrative Role/RoleBinding
manifests/ingress/         Let's Encrypt staging/prod issuers, Ingress
manifests/runtime/         PSA namespace + rejected Pod
manifests/netpol/          deny-all, one allowed path, egress, curl clients
scripts/                   preflight, wait, netpol check, etcd read, reset, smoke
RUNBOOK.md                 step-by-step in slide order
```

## Slide → demo map

| Slide | Demo | Assets |
|---|---|---|
| 9 | who am I / client cert | RUNBOOK only |
| 10 | deploy app | `manifests/stage0/app-pod.yaml` |
| 11 | pod token → API | RUNBOOK |
| 12 | token hygiene | `manifests/stage0/sa-hardened-pod.yaml` |
| 13–14 | NodePort | `manifests/stage0/service-nodeport.yaml` |
| 15 | cluster grows | `manifests/stage0b/*-deploy.yaml` |
| 18 | namespace escape | `manifests/stage0b/escape-pod.yaml` |
| 20 | Secret + etcd | `manifests/secrets/db-secret.yaml`, `scripts/etcd-secret.sh` |
| 21 | mount a Secret | `manifests/secrets/peek-pod.yaml` |
| 25 | token anatomy | RUNBOOK |
| 26–27 | RBAC | `manifests/rbac/*` |
| 30–31 | ingress + TLS | `manifests/ingress/*` |
| 33 | shell / blast radius | RUNBOOK |
| 36 | securityContext | RUNBOOK (`kubectl run`) |
| 37 | PSA | `manifests/runtime/*` |
| 38–39 | NetworkPolicy | `manifests/netpol/*`, `scripts/netpol-check.sh` |

## Notes

- `demo.md` at the repo root is the original `kind`-based write-up; this
  directory supersedes it for rke2 and keeps it as a kind appendix.
- The deck's etcd path (`etcd-kind-control-plane`) and `wiesnly.de` host are
  kind/slide placeholders; this directory uses the rke2 static pod and a
  nip.io host.
- Run `./scripts/reset.sh` between rehearsals.
