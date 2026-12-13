---
theme: neversink-rammelmueller
fonts:
  sans: Roboto
  mono: Roboto Mono
  serif: Roboto Condensed
  weights: "300,400,500,600,700"
drawings:
  persist: false
mdc: true
colorSchema: light
color: blue

layout: cover
transition: slide-left
---

# Kubernetes Security

<div class="subtitle">

Attack surface, controls and trade-offs

</div>

<img src="/img/k8s.png" v-drag="[412,135,687,668]">

<img src="/img/TNG-Logo_groß_mitSchutzzone_weiß.svg" v-drag="[745,-53,215,186]">

::note::
**Lukas Rammelmüller**, _TNG Technology Consulting_ <a href="https://tngtech.com" class="ns-c-iconlink"><mdi-open-in-new /></a>

---
layout: default
---

# The Shopify incident (2018)

<div v-click.hide>

<div class="lead">

One SSRF bug ended in <span class="mark-danger">root on Shopify's containers</span>.

</div>

<div class="context">

A screenshot feature in Shopify Exchange fetched any URL on behalf of the user — including internal addresses.

</div>

</div>

<AttackChainMorph class="chain-stage" :morphed="$clicks >= 1" />

::note::
[HackerOne #341876](https://hackerone.com/reports/341876) · $25,000 bounty · SCARLETEEL repeated the pattern in 2023

<!-- 

- SSRF über Screenshot issue

 -->

---
layout: default
class: k8s-map-slide
---

# The attack surface of a cluster

<K8sOverview />

::note::
Common frames: the 4C model (Cloud, Cluster, Container, Code) and the [cloud native security lifecycle](https://kubernetes.io/docs/concepts/security/cloud-native-security/) (Develop, Distribute, Deploy, Runtime).


---
layout: default
---

# Security depends on context

<div class="context-stage">

<ContextScales />

</div>

<!--

The same cluster can require different controls depending on context.

-->

---
layout: default
---

# Running example: Wiesnly

A fictional startup for booking Oktoberfest tables and ordering beer. It grows through the lecture, and each stage adds a new threat.

<div class="timeline-stage">
  <TrustTimeline />
</div>

::note::
Each step adds a new trust assumption.

---
layout: two-cols-title
columns: is-6
align: l-lm-lt
---

::title::

# <span class="stage-tag s0">Stage 0</span> A fresh cluster

::left::

<SimpleCluster :step="0" />

::right::

## What we have

- One node: API server, kubelet, container runtime
- Images are pulled from public registries
- No policies, no network rules, no other users

## How we talk to it

- `kubectl` and a kubeconfig file
- Setup hands out `admin.conf` with a client certificate
- That certificate is ==cluster-admin==: root for the whole cluster

::note::
"It works on my cluster!" — one developer, `kind create cluster`, everything trusted.

---
layout: two-cols-title
columns: is-5
---

::title::

# The life of an API request

::left::

<RequestPipeline />

::right::

- A request passes up to ==three checkpoints==
  - Authentication: who are you? — cert, token, OIDC → user + groups, else 401
  - Authorization: may you do this? — RBAC, Node · first allow wins, else 403
  - Admission: is this OK? — e.g. Pod Security
- <span class="path-read">Reads</span> stop after authorization

<div class="path-code">

```bash
kubectl get pods
# GET /api/v1/namespaces/default/pods
```

</div>

- <span class="path-write">Writes</span> continue through admission into etcd

<div class="path-code write">

```bash
kubectl apply -f app.yaml
# POST /api/v1/namespaces/default/pods
```

</div>

---
layout: two-cols-title
columns: is-6
---

::title::

# kubeconfig and client certificates

::left::

## Structure

- `clusters`: server URL and CA
- `users`: credentials
- `contexts`: cluster + user + namespace
- Client certificates: ==CN = username, O = groups==
- The API server trusts what the certificate says

::right::

## Pitfalls

- ==No revocation==: a leaked cert stays valid until expiry or CA rotation
- kubeadm certificates are valid for one year
- `system:masters` ==bypasses RBAC completely==
- Since kubeadm 1.29: `admin.conf` → `kubeadm:cluster-admins`, `super-admin.conf` → `system:masters`
- In practice, everyone gets a copy

::note::
No user objects. No password database. Just signed claims.

---
layout: two-cols-title
columns: is-6
---

::title::

# Demo: who am I?

::left::

```bash
kubectl config view --minify

kubectl config view --raw --minify \
  -o jsonpath='{..client-certificate-data}' \
  | base64 -d | openssl x509 -noout -subject -enddate

kubectl auth whoami
kubectl auth can-i --list
```

::right::

- `view` hides the keys, `--raw` shows them
- The certificate subject is the identity: `CN` = user, `O` = group
- `notAfter`: valid for a year, no way to revoke it earlier
- `whoami` asks the API server who it thinks you are
- `can-i --list`: everything, everywhere

::note::
"This is who I am" and "this is what I can do" are the two questions to ask first.

---
layout: two-cols-title
columns: is-6
align: l-lm-lt
---

::title::

# <span class="stage-tag s0">Stage 0</span> Deploying an app

::left::

<SimpleCluster :step="1" />

::right::

```bash
kubectl apply -f app.yaml
```

```yaml
# app.yaml
apiVersion: v1
kind: Pod
metadata:
  name: reservierung
  labels:
    app: reservierung
spec:
  containers:
    - name: reservierung
      image: wiesnly/reservierung:latest
```

<div class="takeaway">

No ServiceAccount in the manifest — ==the pod gets one anyway==.

</div>

---
layout: two-cols-title
columns: is-6
---

::title::

# ServiceAccounts and pod tokens

::left::

- Every namespace has a `default` ServiceAccount
- Every pod runs as one: `default`, unless you say otherwise
- Its token is mounted into the pod as a file
- The pod finds the API via `KUBERNETES_SERVICE_HOST`
- ==Projected tokens==: time-limited, audience-bound, bound to the pod
- `default` has almost no rights — until someone binds rights to it

::right::

## Demo: from inside the pod

```bash
kubectl exec -it reservierung -- sh

cd /var/run/secrets/kubernetes.io/serviceaccount
API=https://kubernetes.default.svc
curl --cacert ca.crt \
  -H "Authorization: Bearer $(cat token)" \
  $API/api/v1/namespaces/default/pods
```

<div class="takeaway">

The risk comes from the ==permissions bound to the token==.

</div>

---
layout: two-cols-title
columns: is-6
---

::title::

# Token hygiene

::left::

- ==One ServiceAccount== per application
- Leave `default` without any rights
- No token mounted unless the app calls the API
- Bind only the RBAC the app needs
- Short-lived tokens are still credentials

::right::

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: reservierung
automountServiceAccountToken: false
---
apiVersion: v1
kind: Pod
metadata:
  name: reservierung
spec:
  serviceAccountName: reservierung
  containers:
  - name: reservierung
    image: wiesnly/reservierung:latest
```

---
layout: two-cols-title
columns: is-6
align: l-lm-lt
---

::title::

# <span class="stage-tag s0">Stage 0</span> Showing it to a colleague

::left::

<SimpleCluster :step="2" />

::right::

```yaml
# service.yaml
apiVersion: v1
kind: Service
metadata:
  name: reservierung
spec:
  type: NodePort
  selector:
    app: reservierung
  ports:
    - port: 80
      nodePort: 30080
```

```bash
kubectl apply -f service.yaml
curl http://<node-ip>:30080
```

---
layout: two-cols-title
columns: is-6
---

::title::

# NodePort: what did we just open?

::left::

## What NodePort does

- Opens a port (30000–32767) on ==every== node, on every interface
- Anyone who reaches a node reaches the app — not just your colleague
- No TLS and no authentication in front of the app
- Bypasses ingress, WAF and central access logs
- `LoadBalancer` builds on NodePort and is often public by default

::right::

## Alternatives

- `ClusterIP`: internal only, the default
- `kubectl port-forward`: tunnels through the API server — authenticated and authorized
- Ingress or Gateway: one controlled entry point with TLS

---
layout: two-cols-title
columns: is-7
align: l-lm-lt
---

::title::

# <span class="stage-tag s0">Stage 0</span> The cluster grows

::left::

<SimpleCluster :step="3" />

::right::

## What changed

- A second node joins the cluster
- More apps: `payment`, `zelte`
- A second developer, same API server

## Time to organize

- Who may touch which app?
- Where do credentials live?
- First reach: ==namespaces and Secrets==

::note::
More apps, more people. It is still one cluster.

---
layout: two-cols-title
columns: is-6
---

::title::

# Kubernetes namespaces

::left::

## Gives you

- A name scope
- An ==attachment point== for RBAC, quotas, Pod Security, NetworkPolicies
- Secret and ConfigMap references within the namespace only
- Cleanup via `kubectl delete namespace`

::right::

## Does not give you

- Network isolation
- Node or kernel isolation
- Protection for cluster-scoped resources
- Any limit on a namespace admin
- A boundary against attackers

::note::
Cluster-scoped resources: `kubectl api-resources --namespaced=false`.

---
layout: default
---

# Kubernetes vs. Linux namespaces

<NamespaceWall />

::note::
Kubernetes namespace = an API object. Linux namespace = a kernel isolation primitive.

---
layout: two-cols-title
columns: is-6
---

::title::

# Shortcuts and a namespace escape

::left::

## Common shortcuts

- `cluster-admin` bound to a namespace's `default` SA
- Helm charts shipping ClusterRoles with `*`
- Debug pods with `privileged: true`

::right::

## Escaping the namespace

```bash
# reservierung talks to payment
kubectl exec -n reservierung deploy/reservierung -- \
  curl payment.payment.svc.cluster.local

# privileged + hostPID
kubectl exec -it escape-pod -- \
  nsenter -t 1 -m -u -i -n -p sh
ps aux
```

::note::
The second command shows `payment` processes. The namespace did not protect them.

---
layout: default
---

# What namespaces still do not provide

| Open question | Where it is answered |
|---|---|
| Who can enter the namespace? | Access management |
| Who can reach pods over the network? | Networking |
| Who can escape to the node? | Runtime security |
| How much can a namespace use? | Quotas |
| Which rules apply inside it? | Policy as code |

<div class="takeaway">

A namespace is a folder, not a wall.

</div>

---
layout: two-cols-title
columns: is-6
---

::title::

# Secrets

::left::

## What a Secret is

- `payment` needs a database password
- A Secret holds it; pods get it as a file or env var
- Looks protected: values hidden in `describe`

## What it is not

- base64 is encoding, ==not encryption==
- etcd stores it in plain text by default
- Reads never reach admission: ==only RBAC guards Secrets==

::right::

## Demo: find the password

```bash
kubectl create secret generic db -n payment \
  --from-literal=password=s3cr3t

# "encrypted"?
kubectl get secret db -n payment \
  -o jsonpath='{.data.password}' | base64 -d

# what etcd stores
kubectl exec -n kube-system etcd-kind-control-plane -- \
  etcdctl --cacert /etc/kubernetes/pki/etcd/ca.crt \
  --cert /etc/kubernetes/pki/etcd/server.crt \
  --key /etc/kubernetes/pki/etcd/server.key \
  get /registry/secrets/payment/db | strings
```

::note::
Encryption at rest comes later: `EncryptionConfiguration` with a KMS provider.

---
layout: two-cols-title
columns: is-6
---

::title::

# Secrets and namespaces

::left::

- A Secret lives in ==one namespace==
- Pods can only reference Secrets in their own namespace
- In etcd, the namespace is just part of the key: `/registry/secrets/payment/db`
- `get` / `list` Secrets in a namespace reads all of them
- Pod creators can ==mount every Secret== there

<div class="takeaway">

The namespace scopes the name, not who can read it.

</div>

::right::

```yaml
# peek.yaml — needs no Secret permissions
apiVersion: v1
kind: Pod
metadata:
  name: peek
  namespace: payment
spec:
  containers:
  - name: peek
    image: busybox
    command: ["cat", "/s/password"]
    volumeMounts:
    - { name: s, mountPath: /s }
  volumes:
  - name: s
    secret: { secretName: db }
```

---
layout: default
---

# Defaults and shortcuts in a fresh cluster

| Default or shortcut | Why it hurts |
|---|---|
| `admin.conf` shared in chat | Long-lived cluster-admin for everyone |
| ServiceAccount token mounted in every pod | Free API identity for any process |
| NodePort as the front door | Open on every node |
| Flat pod network | Any pod reaches any pod |
| Secrets unencrypted in etcd | base64 only; `get` / `list` reveals the contents |
| `:latest`, root, no limits | Mutable, privileged, noisy neighbours |

::note::
None of these is a bug. They are optimizations for getting started.

---
layout: default
class: k8s-map-slide
---

# <span class="stage-tag s1">Stage 1</span> Going live

<K8sOverview :active="['access', 'network', 'ingress', 'control', 'internet', 'admission']" />

::note::
"We're on the internet now." Payment data, an enormous peak load every September, and a hostile outside world.

---
layout: two-cols-title
columns: is-5
align: l-lt-cm
---

::title::

# OIDC for human identities

::left::

## Before

- `admin.conf` copied over chat
- Long-lived client certificates
- No revocation, no MFA, no offboarding

## With OIDC

- The API server trusts an IdP: issuer, client ID, username and group claims
- `kubectl` gets short-lived tokens via a plugin
- MFA and offboarding live in the IdP
- Managed variants: EKS access entries, AKS + Entra ID, GKE identities

::right::

<OidcFlow />

::note::
Bind people through groups, not individual users.

---
layout: two-cols-title
columns: is-7
---

::title::

# Demo: anatomy of a token

::left::

```bash
# a short-lived token, same JWT format as an IdP's
TOKEN=$(kubectl create token default --duration 10m)
echo "$TOKEN"

# decode the payload: iss, aud, sub, exp
jq -R 'split(".")[1] | gsub("-";"+") | gsub("_";"/")
  | @base64d | fromjson' <<< "$TOKEN"

# where verifiers get the signing keys
kubectl get --raw /.well-known/openid-configuration | jq
kubectl get --raw /openid/v1/jwks | jq

# claims → user + groups (token only: no client cert)
SERVER=$(kubectl config view --minify -o jsonpath='{..server}')
kubectl --kubeconfig /dev/null --server "$SERVER" \
  --insecure-skip-tls-verify --token "$TOKEN" auth whoami
```

::right::

- ==Kubernetes is the issuer== here, not an IdP
- Readable by anyone, signed by the issuer
- Keys come from the discovery URL
- `whoami`: claims → user + groups

::note::
Decode locally. Never paste real tokens into jwt.io.

<!--

Side win of OIDC: workload identity.

- The API server is an OIDC issuer for ServiceAccount tokens: see `iss` in the demo (on AKS a public URL)
- A cloud IAM (Entra ID, AWS IAM, GCP) can trust that issuer
- A pod swaps its ServiceAccount token for short-lived cloud credentials: no static cloud keys in Secrets
- Azure Workload Identity, EKS IRSA / Pod Identity, GKE Workload Identity
- Same idea as OIDC for humans, applied to workloads

-->

---
layout: two-cols-title
columns: is-6
align: l-lm-cm
---

::title::

# Role-based Access Control (RBAC)

::left::

May `jane` ==create pods== in `reservierung`?

<div class="code-compact">

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role # what
metadata:
  name: pod-editor
  namespace: reservierung
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["create", "get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding # who + where
metadata:
  name: team-pods
  namespace: reservierung
subjects:
- kind: Group
  name: team-reservierung
roleRef:
  kind: Role
  name: pod-editor
  apiGroup: rbac.authorization.k8s.io
```

</div>

::right::

<RbacFlow />

<!--

- Cert, ServiceAccount token, OIDC: all become user + groups
- Kubernetes stores no users. Only these strings move on
- Authorizer chain: Node → RBAC → webhook. First allow wins, otherwise 403
- RBAC is evaluated by the API server, in memory, on every request

-->

---
layout: two-cols-title
columns: is-6
align: l-lm-cm
---

::title::

# RBAC roles and bindings

::left::

<div class="code-compact">

```bash
# prepared: $SERVER (token demo), ClusterRole secret-reader
kubectl create sa demo -n reservierung
TOKEN=$(kubectl create token demo -n reservierung)
k() { kubectl --kubeconfig /dev/null --server "$SERVER" \
        --insecure-skip-tls-verify --token "$TOKEN" "$@"; }

k get secrets -n reservierung      # Forbidden

# 1: RoleBinding → one namespace
kubectl create rolebinding read-secrets -n reservierung \
  --clusterrole=secret-reader \
  --serviceaccount=reservierung:demo
k get secrets -n reservierung      # ok
k get secrets -n payment           # Forbidden

# 2: ClusterRoleBinding → every namespace
kubectl create clusterrolebinding read-secrets \
  --clusterrole=secret-reader \
  --serviceaccount=reservierung:demo
k get secrets -n payment           # ok
```

</div>

::right::

<RbacMatrix />

::note::
Default ClusterRoles: `cluster-admin`, `admin`, `edit`, `view` — `view` cannot read Secrets.

---
layout: default
---

# RBAC is allow-only: common traps

- `list` / `watch` on Secrets returns ==contents==, not just names
- `create pods` → mount any ServiceAccount or Secret in the namespace
- Powerful verbs and subresources: `pods/exec`, `nodes/proxy`, `serviceaccounts/token`, `impersonate`, `escalate`, `bind`
- Wildcards: `*` also matches resources added in the future
- Binding to `system:authenticated` means ==anyone with any valid identity== (GKE "Sys:All", 2024)
- Built-in protection: you cannot grant rights you do not have — unless you have `escalate` or `bind`
- `system:masters` skips authorization entirely: ==no RBAC rule can restrict it==

::note::
`kubectl auth can-i ... --as=jane --as-group=team-reservierung` is the fastest review tool.

---
layout: default
---

# Where identity controls break the chain

<AttackChain
  class="chain-stage"
  :blocked="[4]"
  :status="{
    0: 'the app still fetches\nany URL it is given',
    1: 'pod calls to node\nmetadata not blocked',
    2: 'kube-env still hands\nout the kubelet cert',
    3: 'nodes may still\nread all pods',
    4: 'blocked: RBAC denies\nreading Secrets',
    5: 'containers still run\nas root by default',
  }"
/>

::note::
Identity shortcuts are gone. The shell problem remains.

<!--

The node credentials still leak — but least-privilege RBAC keeps the Secrets out of reach.

-->

---
layout: two-cols-title
columns: is-6
---

::title::

# <span class="stage-tag s1">Stage 1</span> One front door: Reverse Proxy

::left::

## Why not NodePort or port-forward?

- NodePort: every node, no TLS, exposed by accident
- `port-forward`: needs cluster credentials — not for customers
- Customers need one stable, public address

## The idea: a reverse proxy

- Only the proxy is exposed; apps stay `ClusterIP`
- Ingress controller or Gateway routes by host and path
- Typical reverse proxies: Traefik, Envoy (Envoy Gateway, Istio), F5 NGINX, HAProxy, cloud load balancers

::right::

## What we gain

- <span class="mark-ok">One entry point</span> to watch, patch and harden
- TLS terminated in one place, certificates managed centrally
- Central place for authentication, rate limits, WAF and access logs
- Apps never listen on a node port

<div class="takeaway danger">

**The reverse proxy is now attack surface itself!**

- [IngressNightmare](https://www.wiz.io/blog/ingress-nginx-kubernetes-vulnerabilities) (CVE-2025-1974)<sup>1</sup>
- [nginx2root](https://nginx2root.com/)
- [Traefik CVEs](https://cystack.net/vulnerability-database/providers/traefik/products/traefik)

</div>

::note::
<sup>1</sup> The community ingress-nginx controller was retired in March 2026.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
clicks: 2
---

::title::

# <span class="stage-tag s1">Stage 1</span> TLS at the front door

::left::

<FrontDoorFlow :automated="$clicks >= 1" :encrypted="$clicks >= 2" />

::right::

<div class="code-compact">

<div v-if="$clicks < 1">

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: wiesnly
spec:
  tls:
  - hosts: [wiesnly.de]
    secretName: wiesnly-tls
  rules:
  - host: wiesnly.de
    http:
      paths:
      - path: /reservierung
        pathType: Prefix
        backend:
          service: { name: reservierung, port: { number: 80 } }
```

</div>
<div v-if="$clicks === 1">

```yaml {5-6}
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: wiesnly
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt
spec:
  tls:
  - hosts: [wiesnly.de]
    secretName: wiesnly-tls
  rules:
  - host: wiesnly.de
    http:
      paths:
      - path: /reservierung
        pathType: Prefix
        backend:
          service: { name: reservierung, port: { number: 80 } }
```

</div>
<div v-if="$clicks >= 2">

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: wiesnly
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt
spec:
  tls:
  - hosts: [wiesnly.de]
    secretName: wiesnly-tls
  rules:
  - host: wiesnly.de
    http:
      paths:
      - path: /reservierung
        pathType: Prefix
        backend:
          service: { name: reservierung, port: { number: 80 } }
```

</div>

</div>

<div v-click="2">

- Encrypt inside too, no passthrough: a mesh or the CNI
- Linkerd, Istio: mTLS + identity · Cilium: WireGuard between nodes

</div>

::note::
One entry point, encrypted up to the ingress controller.

---
layout: default
class: k8s-map-slide
---

# <span class="stage-tag s2">Stage 2</span> Assume breach

<K8sOverview :active="['runtime', 'network', 'admission']" />

::note::
"Our app will get hacked eventually." Our own workloads can be compromised.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# <span class="stage-tag s2">Stage 2</span> A shell in reservierung

::left::

<BlastRadius />

::right::

```bash
kubectl exec -it -n reservierung \
  deploy/reservierung -- sh

id                     # uid=0(root): up
curl payment.payment   # answers: sideways
cat /var/run/secrets/kubernetes.io/serviceaccount/token
curl 169.254.169.254   # cloud metadata: out
```

- ==Up==: from the pod to the node
- ==Sideways==: to other workloads
- ==Out==: to the API server and the cloud

::note::
Oktoberfest Saturday, peak load: a dependency bug gives an attacker a shell. What next?

---
layout: default
---

# Up: the kernel is shared

<IsolationStack />

<div class="grid grid-cols-2 gap-x-10 isolation-levers">
<div>

- **Linux namespaces** hide, but root stays UID 0 on the node → `hostUsers: false`
- **cgroups** only limit what you set → `resources.limits`
- **Capabilities**: 14 granted by default → `drop: [ALL]`

</div>
<div>

- **seccomp**: Kubernetes default is *Unconfined* → `RuntimeDefault`
- **AppArmor / SELinux**: profile comes from the node, keep it enabled
- **Kernel**: patch nodes; sandboxes for untrusted code (Outlook)

</div>
</div>

::note::
Container isolation is Linux isolation. The kernel is shared.

<!--
Storyline:

1. Back to the attacker in reservierung. They have a shell. What actually stands between this process and the node?
2. A container is not a box, it is an ordinary Linux process with a few kernel features switched on. Walk the boxes left to right:
   - Linux namespaces: what the process sees (its own PIDs, network, filesystem). Not the Kubernetes namespaces from RBAC. They hide things but do not change who you are: root inside is UID 0 on the node, unless user namespaces remap it (hostUsers: false).
   - cgroups: how much it may use. Without limits, one pod can starve the node, which is attractive on Oktoberfest Saturday.
   - Capabilities: root's powers split into pieces. The runtime still hands out 14 by default, so drop ALL.
   - seccomp: which syscalls are allowed. Kubernetes runs pods Unconfined unless you ask for RuntimeDefault.
   - AppArmor / SELinux: which files and ports, enforced by the node's profile.
3. Punchline (red bar): all of these are features of one kernel, shared by every pod on the node. A single kernel bug walks through every layer at once.
4. So: make each layer as tight as possible, patch the nodes, and for truly untrusted code use a sandbox with its own kernel (gVisor, Kata; Outlook).
5. Transition: the layers only help if a pod spec doesn't switch them off. That is the next slide: dangerous pod fields.
-->

---
layout: default
---

# Up: dangerous pod fields

| Field | Why it is dangerous |
|---|---|
| `hostPath` | Mounts the node filesystem, including the container runtime socket |
| `hostPID` | Sees and signals host processes |
| `hostNetwork` | Bypasses NetworkPolicy and reaches the metadata API directly |
| `hostIPC` | Shares the host IPC namespace |
| `hostPort` | Exposes the pod on the node, past the ingress |
| `privileged: true` | All capabilities, all devices, no seccomp — effectively root on the node |

::note::
BishopFox "Bad Pods" is a good catalogue for review exercises.

---
layout: two-cols-title
columns: is-6
---

::title::

# Up: hardening with securityContext

::left::

<div class="code-compact">

```yaml
securityContext:
  runAsNonRoot: true
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop: [ALL]
  seccompProfile:
    type: RuntimeDefault
```

</div>

- Set at pod level, override at container level
- Root in the container is UID 0 on the node (without user namespaces)
- `readOnlyRootFilesystem` needs an `emptyDir` or similar for writes
- Drop `ALL`, then add back only what the app truly needs
- `RuntimeDefault` seccomp is a sensible baseline

::right::

<div class="code-compact">

```bash
# 1: nginx as usual: runs, as root
kubectl run web --image=nginx
kubectl exec web -- id
# uid=0(root) gid=0(root)

# 2: same image, root not allowed
kubectl run web-nonroot --image=nginx \
  --overrides='{"spec":{"securityContext":
    {"runAsNonRoot":true,"runAsUser":101}}}'
kubectl get pod web-nonroot
# STATUS: CrashLoopBackOff
kubectl logs web-nonroot
# [emerg] mkdir() "/var/cache/nginx/client_temp"
#   failed (13: Permission denied)

# 3: an image built for it
kubectl run web-ok \
  --image=nginxinc/nginx-unprivileged \
  --overrides='{"spec":{"securityContext":
    {"runAsNonRoot":true}}}'
```

</div>

::note::
User namespaces (`hostUsers: false`, on by default since Kubernetes 1.33) make root in the pod an unprivileged user on the node. Needs runtime and kernel support.

---
layout: two-cols-title
columns: is-5
align: l-lm-lm
---

::title::

# Up: enforce it with admission

::left::

<AdmissionFlow />

::right::

## Pod Security Standards

<div class="pss-stage">

<PssLevels />

</div>

- Per namespace, as a label:

```yaml
metadata:
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/warn: restricted
```

- Custom rules beyond PSS: ValidatingAdmissionPolicy (CEL, built in), Kyverno, OPA Gatekeeper

::note::
PSA is admission policy, built in. Roll out `warn` and `audit` before `enforce`.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# Sideways and out: NetworkPolicy

::left::

- Pod network is ==flat==: All pods reach all pods <span class="stage-tag s0">Stage 0</span>
- A NetworkPolicy ==selects pods== by label: 
  - What can a Pod reach? (Egress)
  - What may reach a Pod? (Ingress)
- Selected for a direction: ==everything else is dropped==
- Allow-only and additive (like RBAC)
- Enforced by the ==CNI==: without support, the YAML is accepted and silently ignored
- Mostly works on L3/L4 only, some CNIs have L7 support
- Rules are namespaced
- `hostNetwork` pods bypass it

::right::

<div class="code-compact">

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: from-reservierung
  namespace: payment
spec:
  podSelector:             # protects: these pods
    matchLabels:
      app: payment
  policyTypes: [Ingress]   # this direction is now default-deny
  ingress:
    - from:                # allowed peers
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: reservierung
      ports:
        - port: 80
```

</div>

::note::
Cilium and Calico add L7 and DNS-name rules. Cluster-wide policies for the platform team (AdminNetworkPolicy) are still evolving.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
clicks: 3
---

::title::

# Sideways and out: three policies

::left::

<NetpolSteps :step="$clicks" />

::right::

<div class="code-compact">

<div v-if="$clicks === 0">

No policy yet: ==every path is open==, including `zelte → payment` and the way out.

</div>

<div v-if="$clicks === 1">

```yaml
# 1-deny-all.yaml: lock payment
kind: NetworkPolicy
metadata: { name: deny-all, namespace: payment }
spec:
  podSelector: {}          # every pod in payment
  policyTypes: [Ingress, Egress]
```

</div>

<div v-if="$clicks === 2">

```yaml
# 2-from-reservierung.yaml: open one path
kind: NetworkPolicy
metadata: { name: from-reservierung, namespace: payment }
spec:
  podSelector: {}
  policyTypes: [Ingress]
  ingress:
    - from:
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: reservierung
```

</div>

<div v-if="$clicks === 3">

```yaml
# 3-egress.yaml: close the way out
kind: NetworkPolicy
metadata: { name: egress, namespace: reservierung }
spec:
  podSelector: {}
  policyTypes: [Egress]
  egress:
    - to:                  # DNS
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: kube-system
          podSelector:
            matchLabels:
              k8s-app: kube-dns
      ports:
        - { port: 53, protocol: UDP }
        - { port: 53, protocol: TCP }
    - to:                  # payment, nothing else
        - namespaceSelector:
            matchLabels:
              kubernetes.io/metadata.name: payment
```

</div>

</div>

::note::
The attacker in reservierung still reaches payment: that path is legitimate. NetworkPolicy keeps traffic to the intended paths, nothing more.

---
layout: default
clicks: 1
---

# Where runtime controls break the chain

<AttackChain
  class="chain-stage"
  :blocked="[1, 4, 5]"
  :status="{
    0: 'the SSRF bug is\nstill in the app',
    1: 'blocked: egress policy\ndenies 169.254.169.254',
    2: 'kube-env still holds\nthe kubelet cert',
    3: 'nodes may still\nread all pods',
    4: 'blocked: RBAC denies\nreading Secrets',
    5: 'blocked: PSS restricted,\nno root, no privileged',
  }"
  :fixes="{
    0: 'the app\'s job: input\nvalidation, egress policy',
    2: 'workload identity\nhides node credentials',
    3: 'fixed in 1.32: nodes\nread only their own pods',
  }"
  :wont-fix="[0]"
  :show-fixes="$clicks >= 1"
/>

<!--

These controls break the chain. They do not make the cluster safe.

Click: what would cover the open steps.
- 01 is not a cluster fix: the app must validate input; egress policy limits the damage
- 03 workload identity: the metadata server hides node credentials from pods
- 04 Node authorizer with selectors (Kubernetes 1.32+): nodes read only pods bound to them
- Any step: audit logging and runtime detection
- Defense in depth: no single control carries the whole story

-->

---
layout: default
class: k8s-map-slide
---

# <span class="stage-tag s3">Stage 3</span> More teams on one platform

<K8sOverview :active="['tenancy', 'admission', 'access']" />

::note::
"Five teams on one platform." Colleagues make mistakes.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# Namespaces as a tenancy unit

::left::

<TenancyPackage />

::right::

- Namespace per team or application
- Same standard package in each:
  - OIDC group → RoleBinding to `edit`
  - ResourceQuota and LimitRange against noisy neighbours
  - PSA label and default-deny NetworkPolicy
- Platform team owns ClusterRoles, CRDs, nodes and namespaces; teams do not hand-roll ClusterRoles
- Cloud access per ServiceAccount: workload identity (EKS, GKE, Azure) instead of stored keys
- A namespace admin can still create pods, and thereby reach the node

<div class="takeaway">

A namespace is a tenancy unit for ==colleagues==, not a hard boundary against ==attackers==.

</div>

::note::
The zelte team joins: they get the same package as everyone else, generated, not hand-made.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# Policy as code

::left::

<div class="code-compact">

```yaml
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: wiesnly-registry-only
spec:
  rules:
    - name: only-our-registry
      match:
        any:
          - resources:
              kinds: [Pod]
      validate:
        failureAction: Enforce
        message: "Images only from registry.wiesnly.de"
        pattern:
          spec:
            containers:
              - image: "registry.wiesnly.de/*"
```

</div>

::right::

- Custom admission rules, beyond Pod Security Standards

<div class="tool-cards">
  <div class="tool-card">
    <strong>Kyverno</strong>
    <span>YAML policies: validate, mutate, generate, verify images</span>
    <em>easy to read, another controller</em>
  </div>
  <div class="tool-card">
    <strong>OPA Gatekeeper</strong>
    <span>Rego constraints</span>
    <em>powerful, steeper learning curve</em>
  </div>
  <div class="tool-card">
    <strong>ValidatingAdmissionPolicy</strong>
    <span>CEL, built into the API server</span>
    <em>no extra component, validation only</em>
  </div>
</div>

- Typical rules: images only from our registry, required labels, a NetworkPolicy in every namespace

::note::
Admission checks new requests only. Background scans and reports catch existing resources.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# GitOps as an access model

::left::

<GitOpsFlow />

::right::

- Argo CD or Flux pull from Git: CI needs no credentials for the cluster
- Humans are read-only in production
- Changes go through a pull request and four-eyes review
- Drift is reset automatically
- The GitOps controller is often cluster-admin: scope it per team (Argo CD projects, Flux tenancy) and protect it

::note::
Git history doubles as the change log: who changed what, reviewed by whom.

---
layout: default
class: k8s-map-slide
---

# <span class="stage-tag s4">Stage 4</span> Trusting what you run

<K8sOverview :active="['supply', 'admission', 'access']" />

::note::
"Where does this image actually come from?" Dependencies and CI can be malicious.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# Image references: tags and digests

::left::

<TagDigest />

- An image is a manifest, a config and layers
- Pin by digest; let Renovate keep the pin current

::right::

## Scan and inventory

- Trivy or Grype compare packages with CVE data
- Scan in CI and continuously in the registry
- CVE count is not risk: consider base image, reachability, fix availability
- SBOM: SPDX or CycloneDX
- Provenance: who built it, where, how

::note::
A base image tag moved over the weekend: the same YAML now runs different code.

---
layout: default
---

# Signing and verifying images

<SignatureFlow />

<div class="takeaway">

Keyless signing with Sigstore: the CI identity is the trust anchor. Verification checks ==issuer + subject==, then admission allows or rejects the image.

</div>

::note::
Kyverno `verifyImages` or Sigstore policy-controller. Unsigned images never reach the kubelet.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# Minimal images and registry control

::left::

<ImageLayers />

- Distroless, Chainguard, or `scratch`: fewer CVEs, smaller rebuilds
- Pairs well with `readOnlyRootFilesystem` <span class="stage-tag s2">Stage 2</span>

::right::

## Registry control

- Private registry or pull-through cache
- `imagePullSecrets` handled by the platform
- "Only our registry" as an admission policy <span class="stage-tag s3">Stage 3</span>
- CI identity via OIDC federation instead of stored cloud keys

## Not just images

- Helm charts and operators are supply chain too
- Review the RBAC they install: many ask for cluster-wide rights

---
layout: default
class: k8s-map-slide
---

# <span class="stage-tag s5">Stage 5</span> Prove and detect

<K8sOverview :active="['cross', 'host', 'runtime']" />

::note::
"The City of Munich and the big breweries want proof. An incident asks what happened at 3 a.m." Prevention will fail.

---
layout: two-cols-title
columns: is-7
align: l-lm-lm
---

::title::

# API audit logging

::left::

<div class="code-compact">

```json
{
  "kind": "Event",
  "level": "Metadata",
  "verb": "get",
  "requestURI": "/api/v1/namespaces/payment/secrets/db",
  "user": {
    "username": "system:serviceaccount:reservierung:default"
  },
  "sourceIPs": ["10.244.1.17"],
  "objectRef": {
    "resource": "secrets",
    "namespace": "payment",
    "name": "db"
  },
  "responseStatus": { "code": 200 },
  "annotations": {
    "authorization.k8s.io/decision": "allow"
  }
}
```

</div>

::right::

- Audit policy levels per resource: `None`, `Metadata`, `Request`, `RequestResponse`
- Log Secrets only at `Metadata` level
- Alert on:
  - `exec` into containers
  - Secret reads by unusual identities
  - New ClusterRoleBindings
  - Anonymous requests
- The Kubernetes counterpart to CloudTrail / Azure Activity Log

<div class="takeaway">

Without audit logs, nobody can ==reconstruct what happened==.

</div>

::note::
The stolen token from Stage 2 reads a Secret in payment: one line in the audit log.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# Detect and respond

::left::

<div class="code-compact">

```text
Notice A shell was spawned in a container
  with an attached terminal
  user=root process=sh parent=runc
  k8s.ns=reservierung
  k8s.pod=reservierung-7d9f8-x2k4q
  container=reservierung image=wiesnly/reservierung
```

</div>

- eBPF-based: Falco matches syscall rules, Tetragon can also block
- Audit logs and runtime alerts belong together
- Detection needs a response: who gets woken up?

::right::

<IncidentResponse />

::note::
Back to the Oktoberfest Saturday shell from Stage 2: this time someone notices. Falco output abridged.

---
layout: two-cols-title
columns: is-6
align: l-lm-lm
---

::title::

# Secrets at rest, backups and updates

::left::

## Secrets and backups

- `EncryptionConfiguration` with KMS v2 envelope encryption
- External Secrets Operator syncs into Kubernetes Secrets
- CSI Secrets Store mounts directly, no Secret object
- Backups (etcd snapshots, Velero) contain every Secret: encrypt them, restrict access, test restores

## Baseline

- CIS benchmark and `kube-bench`
- Immutable node OS: Bottlerocket, Talos, Flatcar

::right::

<SupportWindows />

- Upgrade one minor at a time: control plane first, then nodes
- Patch node OS and kernel too <span class="stage-tag s2">Stage 2</span>

::note::
An unpatched cluster undoes every other control in this lecture.

---
layout: default
---

# Outlook: running hostile tenants

<TenancyScale />

<div class="grid grid-cols-2 gap-x-10">
<div>

## Soft vs. hard multi-tenancy

- Tent operators upload their own extensions, e.g. menus: untrusted code by design
- Namespaces plus guardrails are enough for colleagues, not for attackers
- Identities across clusters: SPIFFE

</div>
<div>

## Compliance and real life

- German context: BSI IT-Grundschutz APP.4.4 and SYS.1.6
- NIS2 and DORA push auditability, not just prevention
- Case studies: Hugging Face (2024), SAPwned (2024)
- You do not need the full CNCF landscape to start

</div>
</div>

::note::
Security grows with the threat model. Do not skip the basics while buying the next tool.

---
layout: two-cols-title
columns: is-7
align: l-lt-lt
clicks: 1
---

::title::

# Summary<span v-click="1"> & Resources</span>

::left::

<div class="lead">

Kubernetes has many layers that we can control.

</div>

<div class="summary-list">

- <span class="stage-tag s0">Stage 0</span> **Defaults** favor convenience; namespaces scope, they do not isolate
- <span class="stage-tag s1">Stage 1</span> Every request passes **authentication, authorization, admission**
- <span class="stage-tag s2">Stage 2</span> **Assume compromise**: limit up, sideways and out
- <span class="stage-tag s3">Stage 3</span> Many teams need **guardrails as code**, not trust
- <span class="stage-tag s4">Stage 4</span> Know **what you run**: digests, signatures, small images
- <span class="stage-tag s5">Stage 5</span> **Prove and detect**: audit logs, alerts, a response, patches

</div>

<div class="takeaway panel">

**Match controls to your threat model**, and add them as it grows.

</div>

::right::

<div v-click="1">

## Read

- Kubernetes docs: [*Security Checklist*](https://kubernetes.io/docs/concepts/security/security-checklist/), [*Pod Security Standards*](https://kubernetes.io/docs/concepts/security/pod-security-standards/), [*RBAC Good Practices*](https://kubernetes.io/docs/concepts/security/rbac-good-practices/)
- BSI IT-Grundschutz APP.4.4 Kubernetes
- [HackerOne #341876](https://hackerone.com/reports/341876) (Shopify) and the [SCARLETEEL write-up](https://sysdig.com/blog/cloud-breach-terraform-data-theft/) (Sysdig)

## Practice

- [Kubernetes Goat](https://madhuakula.com/kubernetes-goat/)
- [Bad Pods](https://github.com/BishopFox/badPods) (Bishop Fox)
- CKS certification (Certified Kubernetes Security Specialist)
- Your own cluster: break it, then fix it

</div>
