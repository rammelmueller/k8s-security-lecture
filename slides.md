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

One SSRF bug ended in ==root on Shopify's containers==.

</div>

<div class="context">

A screenshot feature in Shopify Exchange fetched any URL on behalf of the user — including internal addresses.

</div>

</div>

<AttackChainMorph class="chain-morph-stage" :morphed="$clicks >= 1" />

::note::
HackerOne #341876 · $25,000 bounty · SCARLETEEL repeated the pattern in 2023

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
Each attack step landed in a different area — and each area is a place to defend.


---
layout: default
---

# Security depends on context

## Who are you, and where do you run?

Managed or self-hosted? Cloud or on-prem? Shared responsibility changes the answer.

## Who is on the cluster?

One developer, several teams, or external tenants?

## What is at stake?

Customer data, regulation, availability, money?

<div class="takeaway">

The same cluster can require ==different controls== depending on context.

</div>

---
layout: default
---

# Running example: Lieferfix

A fictional food-delivery startup. It grows through the lecture, and each stage adds a new threat.

<TrustTimeline />

::note::
Each step adds a new trust assumption.

---
layout: two-cols-title
columns: is-6
---

::title::

# Stage 0 · A fresh cluster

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
  - Authentication: who are you?
  - Authorization: may you do this?
  - Admission: is this OK?
- Reads stop after authorization

<div class="path-code">

```bash
kubectl get pods
# GET /api/v1/namespaces/default/pods
```

</div>

- Writes continue through admission into etcd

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
---

::title::

# Stage 0 · Deploying an app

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
  name: shop
  labels:
    app: shop
spec:
  containers:
    - name: shop
      image: lieferfix/shop:latest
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
kubectl exec -it shop -- sh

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

# Stage 0 · Showing it to a colleague

::left::

<SimpleCluster :step="2" />

::right::

```yaml
# service.yaml
apiVersion: v1
kind: Service
metadata:
  name: shop
spec:
  type: NodePort
  selector:
    app: shop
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

# Stage 0 · Organizing with namespaces

<K8sOverview :active="['tenancy', 'network', 'runtime', 'admission']" />

::note::
Three namespaces and a test system. It feels tidy. It is still one cluster.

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

# Secrets

- base64 is encoding, ==not encryption==
- Stored unencrypted in etcd by default
- `get` / `list` on Secrets in a namespace reads all of them
- Anyone who can create pods there can mount them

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
# shop talks to payment
kubectl exec -n shop deploy/shop -- \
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

A namespace is a folder, not a wall. Next: what happens when a pod talks to the API?

</div>

---
layout: default
---

# Authentication, authorization, admission

## Authentication · who are you?

x509 certificate, ServiceAccount token, OIDC, webhook, authenticating proxy. The first successful authenticator wins. Result: username + groups.

## Authorization · may you do this?

Node, RBAC, webhook. ==The first allow wins==; if nobody allows: 403. Input: user, groups, verb, resource, namespace.

## Admission · is this OK?

Mutating admission, then validating admission. Built-ins such as Pod Security, plus Kyverno, Gatekeeper or ValidatingAdmissionPolicy.

::note::
Authentication failure is 401. `system:anonymous` exists only if anonymous access is enabled.

---
layout: default
---

# What admission does not cover

- Admission runs for writes: create, update, delete, connect
- Reading a Secret is authorized by RBAC, not admission
- `kubectl exec` is a CONNECT request, so admission sees it
- After etcd, controllers and the kubelet act on the stored object

<div class="takeaway">

This is why `get` and `list` on Secrets are such sensitive permissions.

</div>

---
layout: default
class: k8s-map-slide
---

# Stage 1 · Going live

<K8sOverview :active="['access', 'network', 'control', 'internet', 'admission']" />

::note::
"We're on the internet now." The outside world is hostile.

---
layout: two-cols-title
columns: is-6
---

::title::

# OIDC for human identities

::left::

## Before

- `admin.conf` copied over chat
- Long-lived client certificates
- No revocation, no MFA, no offboarding

::right::

## With OIDC

- The API server trusts an IdP: issuer, client ID, username and group claims
- `kubectl` gets short-lived tokens via a plugin
- MFA and offboarding live in the IdP
- Managed variants: EKS access entries, AKS + Entra ID, GKE identities

::note::
Bind people through groups, not individual users.

---
layout: default
---

# RBAC roles and bindings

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

::note::
`kubectl auth can-i ... --as=jane --as-group=team-shop` is the fastest review tool.

---
layout: two-cols-title
columns: is-6
---

::title::

# Ingress, API exposure and metadata

::left::

## Ingress and Gateway API

- One controlled entry point with TLS
- Gateway API splits roles: infrastructure, platform, app team
- ingress-nginx was retired in March 2026: plan the migration
- IngressNightmare (CVE-2025-1974): the controller itself is attack surface

::right::

## API server and metadata

- Private endpoint or IP allowlist
- Disable or restrict anonymous access
- Metadata: IMDSv2 with hop limit 1
- Prefer workload identity over node credentials
- Block egress to `169.254.169.254/32`

---
layout: default
---

# Cloud metadata and node credentials

- `169.254.169.254` hands out node credentials
- SSRF + metadata is a recurring cloud takeover pattern: Shopify 2018, Capital One 2019, SCARLETEEL 2023
- Countermeasures:
  - IMDSv2 with hop limit 1
  - GKE metadata server / cloud workload identity
  - Egress NetworkPolicy — but `hostNetwork` pods bypass it

<div class="takeaway">

The application bug was the entry point. The ==node identity== made it serious.

</div>

---
layout: default
---

# Where identity controls break the chain

<AttackChain :blocked="[1, 2, 3, 4]" />

<div class="takeaway">

The SSRF may still exist, but the credentials and the token are no longer within reach.

</div>

::note::
Identity shortcuts are gone. The shell problem remains.

---
layout: default
class: k8s-map-slide
---

# Stage 2 · Assume breach

<K8sOverview :active="['runtime', 'network', 'admission', 'access']" />

::note::
"Our app will get hacked eventually." Our own workloads can be compromised.

---
layout: default
---

# Container isolation is Linux isolation

<IsolationStack />

::note::
Container isolation is Linux isolation. The kernel is shared.

---
layout: two-cols-title
columns: is-6
---

::title::

# Hardening pods with securityContext

::left::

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

::right::

- Set at pod level, override at container level
- Root in the container is UID 0 on the node (without user namespaces)
- `readOnlyRootFilesystem` needs an `emptyDir` or similar for writes
- Drop `ALL`, then add back only what the app truly needs
- `RuntimeDefault` seccomp is a sensible baseline

---
layout: default
---

# Dangerous pod fields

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
layout: default
---

# Pod Security Standards

<PsaLadder />

::note::
PSA is admission policy, built in. Roll out `warn` and `audit` before `enforce`.

---
layout: default
---

# NetworkPolicy and default deny

<NetworkPolicyDiagram />

::note::
Default-deny: empty `podSelector` plus `policyTypes: [Ingress, Egress]`. Allow DNS explicitly.

---
layout: two-cols-title
columns: is-6
---

::title::

# Token hygiene and workload identity

::left::

## Token hygiene

- `automountServiceAccountToken: false` when the pod does not need the API
- One ServiceAccount per application
- Minimal RBAC, no shared `default` SA
- Projected tokens are short-lived — still protect them

::right::

## Workload identity

- Pod gets its own cloud IAM role: IRSA / EKS Pod Identity, GKE Workload Identity, Azure Workload Identity
- The ServiceAccount token is an OIDC token
- The cloud trusts the cluster as an identity provider
- Same idea as OIDC for humans, applied to workloads

---
layout: default
---

# Where runtime controls break the chain

<AttackChain :blocked="[0, 1, 2, 3, 4, 5]" />

<div class="takeaway">

These controls break the chain. ==They do not make the cluster safe.==

</div>

---
layout: default
class: k8s-map-slide
---

# Stage 3 · More teams on one platform

<K8sOverview :active="['tenancy', 'admission', 'access']" />

::note::
"Five teams on one platform." Colleagues make mistakes.

---
layout: default
---

# Namespaces as a tenancy unit

- Namespace per team or application
- Standard package per namespace:
  - RoleBinding for the team group
  - ResourceQuota and LimitRange
  - PSA label
  - Default-deny NetworkPolicy
- Platform team owns ClusterRoles, CRDs, nodes and namespaces
- A namespace admin can still create pods — and thereby reach the node

<div class="takeaway">

A namespace is a tenancy unit for ==colleagues==, not a hard boundary against ==attackers==.

</div>

---
layout: default
---

# Policy as code

| Tool | What it is | Trade-off |
|---|---|---|
| Kyverno | Kubernetes YAML policies: validate, mutate, generate, verify images | Easy to read, another controller |
| Gatekeeper | OPA / Rego constraints | Powerful, steeper learning curve |
| ValidatingAdmissionPolicy | CEL, built into the API server (GA 1.30) | No extra component, validation only |

<div class="takeaway">

Typical rules: images only from your registry, required labels, a NetworkPolicy in every namespace.

</div>

::note::
Admission checks new requests only. Background scans and reports catch existing resources.

---
layout: two-cols-title
columns: is-6
---

::title::

# Team RBAC, quotas and GitOps

::left::

## Team access

- OIDC group `team-shop` → RoleBinding to `edit` in namespace `shop`
- ResourceQuota and LimitRange protect the platform from noisy neighbours
- Platform team provides safe defaults; teams do not hand-roll ClusterRoles

::right::

## GitOps as an access model

- Argo CD or Flux pull from Git
- Humans are read-only in production
- Changes go through a pull request and four-eyes review
- Drift is reset automatically
- The GitOps controller is often cluster-admin: protect it

---
layout: default
class: k8s-map-slide
---

# Stage 4 · Trusting what you run

<K8sOverview :active="['supply', 'admission', 'access']" />

::note::
"Where does this image actually come from?" Dependencies and CI can be malicious.

---
layout: two-cols-title
columns: is-6
---

::title::

# Image references: tags and digests

::left::

## Tags and digests

- An image is a manifest, a config and layers
- `registry/repo:tag` is mutable
- `registry/repo@sha256:…` is immutable
- A tag can be moved without changing the deployment YAML
- Pin by digest; let Renovate keep the pin current

::right::

## Scan and inventory

- Trivy or Grype compare packages with CVE data
- Scan in CI and continuously in the registry
- CVE count is not risk: consider base image, reachability, fix availability
- SBOM: SPDX or CycloneDX
- Provenance: who built it, where, how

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
---

::title::

# Minimal images and registry control

::left::

## Smaller attack surface

- Distroless, Chainguard, or `scratch`
- No shell, no package manager
- Fewer CVEs and smaller rebuilds
- Pairs well with `readOnlyRootFilesystem` (Stage 2)

::right::

## Registry control

- Private registry or pull-through cache
- `imagePullSecrets` handled by the platform
- "Only our registry" as an admission policy (Stage 3)
- CI identity via OIDC federation instead of stored cloud keys

---
layout: default
class: k8s-map-slide
---

# Stage 5 · Prove and detect

<K8sOverview :active="['cross', 'host', 'runtime']" />

::note::
"Auditors ask for proof. An incident asks what happened at 3 a.m." Prevention will fail.

---
layout: default
---

# API audit logging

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

---
layout: two-cols-title
columns: is-6
---

::title::

# Runtime detection and secrets at rest

::left::

## Runtime detection

- eBPF-based: Falco matches syscall rules, Tetragon can also block
- Example: a shell in a container
- Detection needs a response: who gets woken up?
- Audit logs and runtime alerts belong together

::right::

## Secrets at rest

- `EncryptionConfiguration` with KMS v2 envelope encryption
- External Secrets Operator syncs into Kubernetes Secrets
- CSI Secrets Store mounts directly, no Secret object
- CIS benchmark and `kube-bench` for the baseline
- Immutable node OS: Bottlerocket, Talos, Flatcar

---
layout: two-cols-title
columns: is-6
---

::title::

# Outlook: running hostile tenants

::left::

## Soft vs. hard multi-tenancy

- Namespaces plus guardrails are enough for colleagues
- Not for attackers: the kernel is shared
- Sandboxed runtimes via `RuntimeClass`: gVisor, Kata
- Dedicated nodes, vCluster, or a cluster per tenant
- mTLS, service mesh, SPIFFE identities

::right::

## Compliance and real life

- German context: BSI IT-Grundschutz APP.4.4 and SYS.1.6
- NIS2 and DORA push auditability, not just prevention
- Case studies: Hugging Face (2024), SAPwned (2024)
- You do not need the full CNCF landscape to start

::note::
Security grows with the threat model. Do not skip the basics while buying the next tool.

---
layout: default
---

# Revisiting the attack chain

| Attack step | Blocked or detected by |
|---|---|
| SSRF in the app | Egress NetworkPolicy, input validation |
| Request to the metadata API | IMDSv2 / metadata concealment, workload identity |
| Node credentials → API | Node authorizer, private API endpoint |
| List pods, read a Secret | Least-privilege RBAC, projected tokens |
| `exec` → root in the container | RBAC, PSA `restricted`, securityContext |
| Any of the above | Audit logging, runtime detection |

<div class="takeaway">

==Defense in depth==: no single control carries the whole story.

</div>

---
layout: default
---

# Summary

1. ==Defaults== favor convenience over security.
2. ==Namespaces== provide scoping, not isolation.
3. ==Authentication, authorization and admission== are the main enforcement points.
4. ==Assume compromise== and limit the blast radius.
5. ==Match controls== to your threat model — and add them as it grows.

---
layout: two-cols-title
columns: is-6
---

::title::

# Resources

::left::

## Read

- Kubernetes docs: [*Security Checklist*](https://kubernetes.io/docs/concepts/security/security-checklist/), [*Pod Security Standards*](https://kubernetes.io/docs/concepts/security/pod-security-standards/), [*RBAC Good Practices*](https://kubernetes.io/docs/concepts/security/rbac-good-practices/)
- BSI IT-Grundschutz APP.4.4 Kubernetes
- [HackerOne #341876](https://hackerone.com/reports/341876) (Shopify) and the [SCARLETEEL write-up](https://sysdig.com/blog/cloud-breach-terraform-data-theft/) (Sysdig)

::right::

## Practice

- [Kubernetes Goat](https://madhuakula.com/kubernetes-goat/)
- [Bad Pods](https://github.com/BishopFox/badPods) (Bishop Fox)
- CKS certification (Certified Kubernetes Security Specialist)
- Your own cluster: break it, then fix it

<div class="takeaway">

==Questions?==

</div>
