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
Beginnen mit einem Beispiel 
- Echter Vorfall, aber gemeldet über Bounty Programm

- Server Side Request Forgery (SSRF) über Screenshot issue
  - Server führt Request aus den der Client nicht ausfürhen kann
- In dem Fall: Gegen die Metadaten API
  - Zu dem Zeitpunkt noch ungesichert weil ein alter Endpunkt (beta) noch verfügbar war
  - Eigentlich nicht erreichbar
- Metadata API liefert unter anderem kube-env, die die Credentials der Node enthält
  - Verwendet um dem Cluster beizutreten 
  - Aber auch Rechte des kubelets -> Cert und private key
- API Server war aus Internet erreichbar
  - Mit dem war list und describe Pods möglich
  - Secret Name gelesen, dann das Secret gesehen
- Mit dem SA Token -> Exec -> Shell im Container mit root in jedem container
-->

---
layout: default
class: k8s-map-slide
---

# The attack surface of a cluster

<K8sOverview />

::note::
Common frames: the 4C model (Cloud, Cluster, Container, Code) and the [cloud native security lifecycle](https://kubernetes.io/docs/concepts/security/cloud-native-security/) (Develop, Distribute, Deploy, Runtime).

<!--
Kubernetes ist ein großes Framework für distributed Computing 
- Sehr viele Layers

Könnte eigene  Vorlesung sein und man ist immer noch nicht fertig ->  Wir werden einige Aspekte davon machen, andere nur erwähnen oder einen kurzen Ausbick geben.

- Wir berühren: API, Acess management, Networking, Runtime Security
- OS / Host-Level ziemlich sicher auslassen.
  - Fragen wie formiere ich einen Cluster? Wie kann ich das Netzwerk drum herum sichern?
  - Welches OS oder Host-Level Maßnahmen wie readonly FS.
  - Extremfall: Trusted Execution Enviroments.
- Audit Logs, Registry, Multi Tenancy wenn Zeit ist, vermutlich nicht


Auch wenn wir nicht das komplette Bild abdecken - genug um eine App live zu bringen. Kommt ja auch immer darauf an, was wir machen wollen.
-->

---
layout: default
---

# Security depends on context

<div class="context-stage">

<ContextScales />

</div>

<!--
Wichtige Fragen um zu entscheiden wie viel ich mich um Security kümmern muss - spoiler Alert: Man ist nie fertig.

Wo ist unser Cluster:
- Managed Cloud
  - Viel wird für uns schon gemacht
- Self-managed in the Cloud
  - Need to do a lot of low-level stuff ourselves (control plan, OS, updates, etcd encryption) - we own the k8s stuff, not only the workloads.
  - Netzwerk segmentieren und absichern
  - Extern erreichbar machen-> Load Balancer
  - Cluster Formation, Token Exchange
- On-prem: Wir müssen alles selbst machen
  - Wir müssen alles selbst machen, auch sowas wie boot etc.


Wer interagiert mit dem Cluster?
- Nur ich selbst? Vieles egal, jedenfalls keine strikte Trennung bzw. RBAC nötig.
  - Bestes Beispiel: Home Server
- Verschiedene Teams mit verschiedenen Apps?
  - Trennung zum Beispiel von Ressourcen
  - Secrets sollten nicht von allen lesbar sein
- Externe Tenants
  - Wenn ich zum Beispiel PaaS machen
  - Strikte Trennung, absolutelz zero Trust

Welche Daten?
- Gehts um eine Demo -> Egal
- Kundendaten müssen sicher sein, aber hat auch Grenzen was man an Aufwand reinstecken kann
- Regulierung
  - Zum Beispiel öffentlicher Sektor hat starke Vorgaben was gehnt, was nicht etc.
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
- That certificate is <span class="mark-danger">cluster-admin: root</span> for the whole cluster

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
class: cert-slide
---

::title::

# kubeconfig and client certificates

::left::

```yaml
apiVersion: v1
kind: Config
clusters:
- name: kind-kind
  cluster:
    server: https://127.0.0.1:6443
    certificate-authority-data: LS0t...
users:
- name: kubernetes-admin
  user:
    client-certificate-data: LS0t...
    client-key-data: LS0t...
contexts:
- name: kind-kind
  context:
    cluster: kind-kind
    user: kubernetes-admin
    namespace: default
current-context: kind-kind
```

::right::

<CertificateAnatomy />

## Demo: who am I?

```bash
kubectl config view --minify     # hides keys; --raw shows them
kubectl config view --raw --minify \
  -o jsonpath='{..client-certificate-data}' \
  | base64 -d | openssl x509 -noout -subject -enddate
kubectl auth whoami              # how the API server sees you
kubectl auth can-i --list        # everything, everywhere
```

::note::
No user objects. No password database. Just signed claims.

<!-- 
Kubeconfig enthält in dem Fall unsere credentials - Secret!
- Nicht ins Git

Was passiert damit?
- Basically mutual TLS
- Wir rufen den Server an, der zeig sein Zertifikat, wir verifizieren
- Wir schicken unser Cert -> Ist das cluster CA und noch gültig? OK

X509 Certtificate
- Kennen wir von TLS - verknüpft einen public Key mit einer Identität
- Einige Felder drinnen: 
  - Issuer, Gültigkeit, 
  - Subject -> Da steht CN und O (Organization)
  - Public Key
  - Signature, so dass nix verändert werden kann

Demo 1

Wichtig: Zertifikat selbst authorisiert nicht - das macht der nächste Schritt basierend auf dne Gruppen die im Zertifikat stehen.
- In dem Fall nicht mal das `system: masters` ist einfach direkt vorbei an RBAC, darf alles.

Demo2

 -->

---
layout: default
---

# Client certificate pitfalls

- ==No revocation==: a leaked cert stays valid until expiry or CA rotation
- kubeadm certificates are valid for one year
- `system:masters` bypasses RBAC completely
- Since kubeadm 1.29: `admin.conf` → group `kubeadm:cluster-admins`
  - Break-glass only: `super-admin.conf` → `system:masters`
- In practice, often everyone gets a copy
  - ==Catch it early== or it will spread (or you'll need a new cluster)

<RoughCallout tone="ok">

**Prefer other solutions:**
- **OIDC/SSO** for humans (IdP, MFA, offboarding)
- **short-lived ServiceAccount tokens / workload identity** for workloads
- managed access via **EKS access entries, AKS + Entra ID, GKE identities**.

</RoughCallout>

<!-- 

Kube API Server kontrolliert nicht ob das Zertifikat invalidiert wurde - gilt immer so lange wie angegeben.
- Das alleine schon ein Grund die nicht rauszugeben
- Schwierig wieder einzufangen wenn die mal raus sind. Um zu tauschen müssen wir die CA rotieren - das hat aber Einfluss auf alles was im Cluster passiert. Einzeln geht nicht.
- Gilt ein Jahr (CA sogar 10)

 -->


---
layout: two-cols-title
columns: is-6
align: l-lm-lt
clicks: 1
---

::title::

# <span class="stage-tag s0">Stage 0</span> Deploying an app

::left::

<SimpleCluster :step="1" />

::right::

<div class="code-compact">

```bash
kubectl apply -f manifests/stage0/app-pod.yaml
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
    image: nginx:1.27-alpine
    command: ["/bin/sh", "-c"]
    args:
    - apk add --no-cache curl >/dev/null 2>&1 || true;
      exec nginx -g 'daemon off;'
    ports:
    - containerPort: 80
```

</div>

<RoughCallout v-click>

No ServiceAccount in the manifest — the pod gets one anyway.

</RoughCallout>

<!-- 

- Normaler Cluster so wie wir den erstmal aufsetzen
- Interkation mit admin cert wo wir wissen, dass das schlecht ist aber OK for now
- Jetzt: Erste App, wir deployen unser manifest, app läuft
- Typisch am Anfang: Public registries
  - Das muss nicht schlecht sein, geht aber sicherer
  - Kommen wir später noch dazu

Soweit so gut. Was übersieht man hier gerne?
- ServiceAccount
- Das ist wie Pods mit der API reden
- Wird per default dem Pod zur Verfügung gestellt, erlaubt mit der API zu reden


 -->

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

<RoughCallout tone="danger">

The risk comes from **permissions bound to the token**.

</RoughCallout>

::right::

## Demo: from inside the pod

```bash
kubectl exec -it reservierung -- sh

# API Host
echo $KUBERNETES_SERVICE_HOST

# Token lives here
cd /var/run/secrets/kubernetes.io/serviceaccount
cat token

# Try reading the pods in the namespace
curl --cacert ca.crt \
  -H "Authorization: Bearer $(cat token)" \
  https://$KUBERNETES_SERVICE_HOST/api/v1/namespaces/default/pods
```

```bash
# From outside: what can the pod's identity do?
kubectl auth can-i --list \
  --as=system:serviceaccount:default:default \
  -n default
```

<!-- 
- Sergi
- Automounted für Convenience => Alles funktioniert einfach wenn man was applied.
  - Ist low-privilege, sollte man aber wissen
- Früher war das langlebig, mittlerweile rotiert das kubelet den Token
  - Das sind projected 
- Gefahr mit default: Kann sein, dass über die Zeit Rechte dazukommen 
  - Misconfiguration
-->

---
layout: two-cols-title
columns: is-6
---

::title::

# Token hygiene

::left::

- Best practice: No token should be mounted unless the app calls the API
- ==One ServiceAccount== per application
- Leave `default` without any rights
- Give the token only the permissions the app needs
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

```bash
kubectl apply -f manifests/stage0/service-nodeport.yaml
```

```yaml
# service-nodeport.yaml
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
    targetPort: 80
    nodePort: 30080
```

```bash
curl http://<worker-ip>:30080
curl http://<master-ip>:30080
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
- ==Unintended exposure==: public node IPs or an open security-group rule make it reachable — and scannable — from the internet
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
align: l-lm-lt
class: namespaces-slide
---

::title::

# Kubernetes namespaces

::left::

<SimpleCluster :step="3" :namespaces="true" />

::right::

## Gives you

- A name scope
- An ==attachment point== for RBAC, quotas, Pod Security, NetworkPolicies
- Secret and ConfigMap references within the namespace only
- Cleanup via `kubectl delete namespace`

## Does not give you

- Network isolation
- Node or kernel isolation
- Protection for cluster-scoped resources
- Any limit on a namespace admin
- A boundary against attackers

::note::
Cluster-scoped resources: `kubectl api-resources --namespaced=false`.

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

## Demo 1: cross-namespace call

```bash
kubectl exec -n reservierung deploy/reservierung -- \
  curl payment.payment.svc.cluster.local
```

## Demo 2: hostPath node logs

```bash
kubectl apply -f manifests/stage0b/log-peek-pod.yaml
kubectl exec -n reservierung log-peek -- ls /hostlogs
kubectl exec -n reservierung log-peek -- \
  sh -c 'tail -n 5 /hostlogs/payment_*/payment/*.log'
```

<div class="small">

Explanation:

- `hostPath` mounts a node directory (`/var/log/pods`) into the Pod
- `ls` shows `payment_*` logs — the namespace did not protect them

</div>

::note::
Demo 1's request shows up in `payment`'s log. The namespace did not protect it.

---
layout: default
---

# Kubernetes vs. Linux namespaces

<NamespaceWall />

::note::
Kubernetes namespace = an API object. Linux namespace = a kernel isolation primitive.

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
| Who acts across namespaces? | Platform / controllers |

<RoughCallout>

A namespace is a folder, not a wall — an API scope, not node, network or kernel isolation.

</RoughCallout>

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

<RoughCallout>

The namespace scopes the name, not who can read it.

</RoughCallout>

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
| `:latest`, root, no limits | Mutable, privileged, noisy neighbors |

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

# One front door: Reverse Proxy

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

<RoughCallout tone="danger">

**The reverse proxy is now attack surface itself!**

- [IngressNightmare](https://www.wiz.io/blog/ingress-nginx-kubernetes-vulnerabilities) (CVE-2025-1974)<sup>1</sup>
- [nginx2root](https://nginx2root.com/)
- [Traefik CVEs](https://cystack.net/vulnerability-database/providers/traefik/products/traefik)

</RoughCallout>

::note::
<sup>1</sup> The community ingress-nginx controller was retired in March 2026.

---
layout: two-cols-title
columns: is-6
align: l-lt-lt
clicks: 2
---

::title::

# TLS at the front door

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

<!--
- Pfad dangerous!
  - Auch was, das man mit Admission Control lösen kann
-->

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
align: l-lm-lt
---

::title::

# A shell in `reservierung`

::left::

<BlastRadius />

::right::

## Where to attack?
- Up: from the pod to the node
- Sideways: to other workloads
- Out: to the API server and the cloud

## Exec into the Pod
```bash
kubectl apply -f demos/manifests/pod-reservierung.yaml
kubectl exec -it -n reservierung pod/reservierung -- sh

id                     # uid=0(root): up
curl payment.payment   # answers: sideways
cat /var/run/secrets/kubernetes.io/serviceaccount/token
curl 169.254.169.254   # cloud metadata: out
```



---
layout: default
---

# Up: the kernel is shared

<IsolationStack />

<div class="grid grid-cols-2 gap-x-10 isolation-levers">

<div>

- **Linux namespaces** hide what a process sees (PIDs, net, mounts), not who it is: container root is UID 0 on the node → `hostUsers: false` adds a user namespace
- **cgroups** limit CPU and memory, not permissions; without limits one pod can starve the node → set `resources.limits`
- **Capabilities** split root's powers into pieces; runtimes grant ~14 by default → `drop: [ALL]`, add back only what the app needs

</div>

<div>

- **seccomp** filters which syscalls a process may make; Kubernetes defaults to *Unconfined* → set `seccompProfile` to `RuntimeDefault`
- **AppArmor / SELinux** restrict which files and ports the process may use via a node profile → keep it enabled
- **Kernel** is shared by every pod: one kernel bug crosses all layers → patch nodes; use gVisor/Kata for untrusted code

</div>
</div>

::note::
Container isolation is Linux isolation. The kernel is shared.

<!--
Storyline:

Angenommen ein Angreifer hat eine shell in unserem Pod - was gibts hier für Mechanismen? 
Ist der Container nicht ohnehin getrennt?
- Ja und nein.
- Container ist am Ende ein Prozess am Host - macht genau so Syscalls zum Kernel am Ende

Aber, es gibt Mechanismen den einzuschränken:

1. Linux Namespaces: Legt fest was der container sieht
  - Welche Prozesse, welche sockets, welche mounts, welche netzwerk devices, IP, shared memory, ...
  - Im wesentlichen legt die Container Runtime (bei k8s meistens containerd bzw. runc) den namespace an 
  - Kann rechte vergeben und wegnehmen - sehen wir gleich
2. Cgroups: 
  - Welche Ressourcen kann der Prozess verwenden - also wie viel RAM und CPU. 
  - Steuern wir über die RessourceLimits (nicht Requests, das ist für Scheduling)
  - Wenn das nicht gesetzt ist können wir zum Beispiel andere Workloads auf der Node aushungen (noisy neihbor)
3. Capabilities
  - Erlauben was ein Prozess tun kann, aber feingranularer alls 
  -  Statt all-or-nothing kann man einzelne Rechte an Prozesse vergeben
    - CAP_NET_BIND_SERVICE -> Niedrige Ports Binden
    - CAP_SYS_ADMIN -> quasi root
4. Seccomp
  - Secure computing
  - Welche syscalls der Prozess machen darf
  - Kann man zB mit `strace` anschauen
  - Gibt Profile die vorgegeben sind, man kann aber auch selbst feingranulare Profile installieren
5. AppArmor / SELinux
  - Linux Security Module, beide sehr ähnlich (path vs. labels)
  - Auch ein Profile das einem Prozess zugeordnert wird, der Prozess darf dan gewisse Sachen
  - Zum Beispiel Files access oder Sockets verwenden
  - Selbes für alle Capabilities
  - Die Policies werden in den kernel geladen und vom Kernel enforced (LSM hook)
  - Node muss richtig konfiguriert sein (LSM enabled, profile installiert)

Viele Hebel die man stellen kann - wie gesagt, viele über Konfiguration. Es gibt ein paar gefährliche Hebel.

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
| `hostPort` | Exposes the pod on the node, past the ingress |
| `hostIPC` | Shares the host IPC namespace |
| `privileged: true` | All Linux capabilities, all devices, no seccomp — effectively root on the node |

::note::
Also applies to `initContainers` and `ephemeralContainers` · `capabilities.add: SYS_ADMIN` is privileged-lite (next slide).

<!-- 

Das sind nicht alle, aber klassische Escapes.

- hostPath: Kann viele Files exposen die problematisch sind (Secrets, Sockets). Kann zum Beispiel privileged Container laufen lassen wenn man socket Zugriff hat.
- hostPID: Man sieht die Prozess auf dem Host. Wenn man privileged ist, kann man die Proyesse steuern
- hostNetwork: 
  - Wie wenn man das bei Docker macht 
  - man benutzt vor allem die selbe IP wie wie die Node
  - Ports binden direkt, NetworkPolicies greifen nicht
- hostPort: 
  - Weniger dramatisch, aber Port auf Node nicht auf Container -> Auch am Ingress vorbei.
  - Netpols klappen aber noch
- hostIPC:
  - Inter Process Communication
  - Kann host Kommunikation zwischen den Prozessen lesen/schreiben
  - Nicht root, aber Information Leak oder Veränderung
- privileged: true
  - Basically root, man kann im wesentlichen alles machen

Warum gibts die überhaupt wenn die so gefährlich sind?
- Pods von k8s selber brauchen Rechte um Dinge auf den Nodes zu machen
- CNIs zum Beispiel konfigurieren das Host Network und bauen tunnels, virtuelle devices etc.

Kubernetes macht keine Unterscheidung zwischen System oder user Workloads - man kann sich das aber selber einschränken.

 -->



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

- Set some defaults at pod level, override at container level
- Root in the container is UID 0 on the node (without user namespaces)
- `readOnlyRootFilesystem` needs an `emptyDir` or similar for writes
- Drop `ALL`, then add back only what the app truly needs
- `RuntimeDefault` seccomp is a sensible baseline

::right::

## Demo: same shell, hardened pod

<div class="code-compact">

```bash
# 1: apply the hardened pod manifest
kubectl apply -f demos/manifests/pod-hardening.yaml
```

</div>

<div class="code-compact">

```bash
# 2: same shell actions, now blocked
kubectl exec -it hardened -- sh
id                              # uid=1000, not root
touch /pwned                    # Read-only file system
grep CapEff /proc/self/status   # CapEff: 0000000000000000
```

</div>

::note::
User namespaces (`hostUsers: false`) map root in the pod to an unprivileged user on the node.

---
layout: two-cols-title
columns: is-5
align: l-lt-lt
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
align: l-lt-lt
---

::title::

# Sideways and out: NetworkPolicy

::left::

- Pod network is flat: All pods reach all pods <span class="stage-tag s0">Stage 0</span>
- A NetworkPolicy selects pods by label: 
  - What can a Pod reach? (Egress)
  - What may reach a Pod? (Ingress)
- Selected for a direction: ==everything else is dropped==
- Allow-only and additive (like RBAC)
- Enforced by the ==CNI==: without support, the YAML is accepted and silently ignored
- Mostly works on L3/L4 only, some CNIs have L7 support (Cilium)
- Rules are namespaced (Cilium has `CiliumClusterwideNetworkPolicy`)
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
align: l-lt-lt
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

::note::
Three of six steps are blocked. The rest needs app fixes and newer Kubernetes defaults.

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
align: l-lt-lt
---

::title::

# Namespaces as a tenancy unit

::left::

<TenancyPackage />

::right::

- Namespace per team or application
- Same standard package in each:
  - OIDC group → RoleBinding to `edit`
  - ResourceQuota and LimitRange against noisy neighbors
  - PSA label and default-deny NetworkPolicy
- Platform team owns ClusterRoles, CRDs, nodes and namespaces; teams do not hand-roll ClusterRoles
- Cloud access per ServiceAccount: workload identity (EKS, GKE, Azure) instead of stored keys
- A namespace admin can still create pods, and thereby reach the node

<RoughCallout>

A namespace is a tenancy unit for **colleagues**, not a hard boundary against **attackers**.

</RoughCallout>

::note::
The zelte team joins: they get the same package as everyone else, generated, not hand-made.

---
layout: two-cols-title
columns: is-6
align: l-lt-lt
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
align: l-lt-lt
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
align: l-lt-lt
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

<RoughCallout>

Keyless signing with Sigstore: the CI identity is the trust anchor. Verification checks **issuer + subject**, then admission allows or rejects the image.

</RoughCallout>

::note::
Kyverno `verifyImages` or Sigstore policy-controller. Unsigned images never reach the kubelet.

---
layout: two-cols-title
columns: is-6
align: l-lt-lt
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
align: l-lt-lt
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

<RoughCallout>

Without audit logs, **nobody can tell** what happened.

</RoughCallout>

::note::
The stolen token from Stage 2 reads a Secret in payment: one line in the audit log.

---
layout: two-cols-title
columns: is-6
align: l-lt-lt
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
align: l-lt-lt
---

::title::

# Secrets at rest, backups and updates

::left::

## Encryption and backups

- `EncryptionConfiguration` with KMS v2 envelope encryption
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
- <span class="stage-tag s2">Stage 2</span> **Assume breach**: limit up, sideways and out
- <span class="stage-tag s3">Stage 3</span> Many teams need **guardrails as code**, not trust
- <span class="stage-tag s4">Stage 4</span> Know **what you run**: digests, signatures, small images
- <span class="stage-tag s5">Stage 5</span> **Prove and detect**: audit logs, alerts, a response, patches

</div>

<RoughCallout>

**Match controls to your threat model**, and add them as it grows.

</RoughCallout>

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
