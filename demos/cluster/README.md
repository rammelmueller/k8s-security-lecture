# Cluster prerequisites (rke2, two EC2 nodes)

These demos assume an existing rke2 cluster with one server and one agent. This
file is the checklist to make that cluster demo-ready; it does **not** install
rke2.

## Shape

- One server (also the only etcd member) and one agent. No etcd HA — fine for a
  lecture, say so if asked.
- rke2's default CNI is **Canal** (Calico + Flannel). Calico enforces
  NetworkPolicy, so the netpol demo works without swapping to Cilium.
- The server runs the API, etcd and platform components; the agent runs the
  demo workloads.

## Node labels

The manifests pin workloads with `nodeSelector: demo: app` so `payment`,
`reservierung` and the escape pod land on the same node.

```bash
./cluster/node-labels.sh
kubectl get nodes -L demo
```

Expected: the server has `demo=infra`, the agent has `demo=app`.

## Networking and security groups

Open at least:

| Port | Proto | Source | Why |
|---|---|---|---|
| 6443 | TCP | your IP | kubectl / API |
| 9345 | TCP | node ↔ node | rke2 supervisor |
| 2379–2380 | TCP | node ↔ node | etcd |
| 8472 | UDP | node ↔ node | Canal VXLAN |
| 10250 | TCP | node ↔ node | kubelet |
| 80, 443 | TCP | 0.0.0.0/0 | Ingress + Let's Encrypt HTTP-01 |
| 30080 | TCP | 0.0.0.0/0 | NodePort demo |

`6443` should be restricted to the speaker's IP. `80/443` must be reachable
from the internet for Let's Encrypt.

## kubeconfig and the admin identity

rke2 writes `/etc/rancher/rke2/rke2.yaml`. It is a client certificate with
`CN=system:admin, O=system:masters` — the who-am-I demo shows a group that
bypasses RBAC. Copy it locally and point it at the server's public IP (the
server must list that IP in `tls-san`):

```bash
sudo cp /etc/rancher/rke2/rke2.yaml ~/.kube/rke2.yaml
# then edit ~/.kube/rke2.yaml: server: https://<public-ip>:6443
export KUBECONFIG=~/.kube/rke2.yaml
kubectl get nodes
```

## Ingress

Check whether the rke2 version still ships `rke2-ingress-nginx`:

```bash
kubectl get pods -A | grep -E 'ingress-nginx|traefik'
kubectl get ingressclass
```

- If it is present, use it: `ingressClassName: nginx` (the manifests already
  set this) and open 80/443. The controller uses host ports, so no cloud load
  balancer is needed.
- If it is absent (the community ingress-nginx controller was retired in 2026;
  the deck mentions this), install one. The manifests assume ingress-nginx:

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm install ingress-nginx ingress-nginx/ingress-nginx \
  -n ingress-nginx --create-namespace \
  --set controller.kind=DaemonSet \
  --set controller.hostPort.enabled=true \
  --set controller.service.type=ClusterIP
```

A DaemonSet with host ports puts the controller on every node, so the nip.io
host can point at any node. If you tainted the server, add a toleration (or
install the controller only on the untainted node and point nip.io there).

If you use Traefik instead, set `ingressClassName: traefik` and replace the
`nginx.ingress.kubernetes.io/rewrite-target` annotation with an equivalent
middleware; otherwise `/reservierung` returns 404.

## cert-manager

```bash
kubectl get pods -n cert-manager
```

If missing:

```bash
helm repo add jetstack https://charts.jetstack.io
helm repo update
helm install cert-manager jetstack/cert-manager \
  -n cert-manager --create-namespace \
  --set crds.enabled=true
```

On older charts the CRD flag is `--set installCRDs=true`.

## nip.io hostname (no DNS setup)

Let's Encrypt cannot issue for an IP, so use nip.io, which resolves
`<anything>.<ip>.nip.io` to that IP:

```bash
# Run this ON the ingress node, or take the public IP from the EC2 console.
# `curl` on your laptop returns the laptop's IP, not the node's.
NODE_IP=$(curl -s https://checkip.amazonaws.com)
HOST="wiesnly.${NODE_IP//./-}.nip.io"
echo "$HOST"          # e.g. wiesnly.203-0-113-10.nip.io
getent hosts "$HOST"  # should show the public IP
```

Point it at the node that terminates ingress (the server if you installed the
controller there; both nodes if it is a DaemonSet). That node needs a public
IP or Elastic IP reachable on 80/443; a purely private node cannot get a
Let's Encrypt certificate this way.

## etcd access for the Secrets demo

The deck's kind paths do not exist here. On rke2:

- etcd is a static pod in `kube-system`, labelled `component=etcd`.
- Certificates live under `/var/lib/rancher/rke2/server/tls/etcd/`
  (`server-ca.crt`, `server-client.crt`, `server-client.key`).

`scripts/etcd-secret.sh` uses the static pod. If `etcdctl` is not runnable
there, apply `manifests/secrets/etcd-inspect-pod.yaml` and read its logs.

**Important:** the Stage 0 Secret demo expects plaintext in etcd. If the
cluster was installed with `secrets-encryption: true`, the value is ciphertext.
Keep it off for this demo (the Stage 5 slide is spoken, not run).

## Cloud metadata demo

The blast-radius slide runs `curl 169.254.169.254`. For a non-empty answer:

- attach an IAM role to the node, and
- allow pods to reach IMDS: use IMDSv2 with `http-put-response-hop-limit: 2`
  (or IMDSv1). With hop limit 1 the request from a pod is blocked — which is
  the *safer* default you can show as the countermeasure.

## Quick checks

```bash
./scripts/preflight.sh
./scripts/smoke.sh
```
