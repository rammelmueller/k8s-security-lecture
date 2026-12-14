# Solution — A reasonably secure Wiesnly cluster

Reference implementation for `practice/README.md`. Everything is plain YAML plus
small bash scripts; generated keys, tokens and the database password never
touch the repository.

## Prerequisites

- Kubernetes >= 1.30 (for `ValidatingAdmissionPolicy` v1; the pinned Traefik
  chart also requires >= 1.30)
- A CNI that actually enforces `NetworkPolicy` (Calico, Cilium or Canal)
- `kubectl`, `helm` and `openssl` on the machine running the scripts, plus
  cluster-admin access
- No other ingress controller occupying host ports 80/443
- Network access to pull the pinned application image and the Traefik chart /
  image
- For `./verify.sh`, network reachability from the client to one node on TCP
  80/443 (or run it on a node)

## Usage

```bash
cd practice/solution

# Optional: set the hostname and the node IP serving Traefik.
# HOST defaults to wiesnly.local; verify.sh uses curl --resolve, so no DNS
# entry is required. NODE_IP is auto-detected from a Traefik pod's node.
export HOST=wiesnly.203-0-113-10.nip.io
export NODE_IP=203.0.113.10

./apply.sh
./verify.sh
./cleanup.sh            # remove the app resources, keep Traefik
./cleanup.sh --traefik  # also uninstall Traefik
```

The generated certificate is valid for `HOST`. With the default
`wiesnly.local` you can test manually:

```bash
curl --cacert <(kubectl get secret wiesnly-tls -n reservierung \
  -o go-template='{{index .data "ca.crt"}}' | base64 -d) \
  --resolve "wiesnly.local:443:${NODE_IP}" \
  https://wiesnly.local/reservierung
```

For a real browser/public setup point a DNS name (or nip.io name) at `NODE_IP`
and use that as `HOST`.

## Layout

```
practice/solution/
├── apply.sh
├── verify.sh
├── cleanup.sh
├── README.md
└── manifests/
    ├── 00-namespaces.yaml           # namespaces, PSS labels, quotas, LimitRanges
    ├── 01-rbac.yaml                 # ServiceAccounts + namespaced developer binding
    ├── 02-apps.yaml                 # hardened Deployments/Services, digest-pinned image
    ├── 03-networkpolicies.yaml      # default-deny, DNS, ingress and payment path
    ├── 04-admission-policy.yaml     # ValidatingAdmissionPolicy + binding
    ├── 05-middleware.yaml           # Traefik StripPrefix for /reservierung
    ├── 06-ingress.yaml.tpl          # Ingress with __HOST__ placeholder
    └── traefik-values.yaml          # Traefik Helm values
```

## How the requirements are met

**Tenancy and quotas**

- `reservierung`, `payment` and `zelte` each carry
  `pod-security.kubernetes.io/{enforce,audit,warn}: restricted` and the label
  `wiesnly.de/managed: "true"`.
- Each namespace has a `ResourceQuota` and a `LimitRange`.

**Identity and RBAC**

- Each app has its own `ServiceAccount` with
  `automountServiceAccountToken: false`; the `default` ServiceAccount is also
  patched to not automount tokens.
- No RBAC is bound to the app ServiceAccounts or to `default`.
- `developer` in `reservierung` is bound with a namespaced `RoleBinding` to the
  built-in `edit` ClusterRole. It can manage `reservierung` but has no rights in
  `payment` and no cluster-scoped rights. `verify.sh` mints a short-lived token
  via `kubectl create token` and tests it with an empty kubeconfig, so the
  admin client certificate is never handed out.
- `payment/db` is generated at apply time with `openssl rand`; the password is
  not stored in git.

**One front door and TLS**

- Traefik (Helm chart `43.3.0`) runs as a DaemonSet in `traefik`, using host
  ports 80 and 443, a `ClusterIP` Service, HTTP→HTTPS redirect, and no
  dashboard.
- App Services are all `ClusterIP`. Only an Ingress for `HOST` exposing
  `/reservierung` exists; Traefik `StripPrefix` middleware removes the prefix
  before forwarding to nginx on port 8080.
- `apply.sh` creates a local CA and a server certificate for `HOST` at runtime
  and stores it in the TLS Secret `reservierung/wiesnly-tls` (including
  `ca.crt` for verification). This is a self-signed CA variant, which the
  assignment allows; for a public setup use cert-manager/Let's Encrypt.

**Assume breach**

- All app containers run as UID/GID 101, `runAsNonRoot`, without privilege
  escalation, with all capabilities dropped, `RuntimeDefault` seccomp, and a
  read-only root filesystem. Writable paths are `emptyDir` mounts at `/tmp`
  and `/var/cache/nginx`.
- All namespaces enforce Pod Security `restricted`.
- NetworkPolicies default-deny both directions in every app namespace. Only
  DNS to `kube-system/kube-dns` is allowed everywhere; Traefik may reach
  `reservierung:8080`; `reservierung` may reach `payment:8080`. `zelte` has no
  additional ingress or egress.
- The image is pinned to
  `ghcr.io/nginxinc/nginx-unprivileged@sha256:e234d4f7e346c098f7b22245690372382aded5be988611eb2c53ae62231eece7`.
- `ValidatingAdmissionPolicy` `wiesnly-images` (with `Deny` binding) rejects
  Pods in the managed namespaces whose containers, init containers or
  ephemeral containers are not digest-pinned to the allowlist
  `ghcr.io/nginxinc/nginx-unprivileged@sha256:...`. It is scoped by namespace
  selector so Helm-installed platform components in `traefik` are unaffected.

## What verify.sh checks

- HTTP redirects to HTTPS; HTTPS `/reservierung` returns 200 with the local CA.
- All app Services are `ClusterIP`; Traefik exposes host ports 80/443.
- PSS `restricted` label, ResourceQuota, LimitRange, digest-pinned images and
  disabled token automount for each app namespace.
- Privileged, root and hostPath pods are rejected by Pod Security; unpinned
  images and images outside the allowlist are rejected by the admission policy.
- `reservierung → payment` returns 200; `zelte → payment`,
  `zelte → reservierung` and `reservierung → example.com` fail; DNS resolution
  works.
- The `developer` token can work in `reservierung`, cannot read Secrets or
  create pods in `payment`, and cannot read Nodes or create ClusterRoleBindings.
- `default` and the `reservierung` ServiceAccount have no Secret rights; the
  `payment/db` Secret exists.

Expected result: all checks print `PASS`, summary ends with `0 failed`.

## Notes and limits

- If the cluster's CNI ignores NetworkPolicy, the YAML is accepted but the
  network checks in `verify.sh` fail. Install Cilium or Calico first.
- Platform namespaces (`traefik`) are intentionally outside the app policy,
  PSS and quota scope; the assignment targets the three Wiesnly namespaces.
- Kubernetes Secret volume references are namespace-local, so a Pod cannot
  literally reference another namespace's Secret by name. The relevant control
  is that the `developer` identity cannot create Pods in `payment` and cannot
  read its Secrets; `verify.sh` checks both, alongside the hostPath/privileged
  rejections.
- `cleanup.sh` deletes the app namespaces and cluster-scoped admission policy.
  It leaves Traefik and its CRDs in place unless `--traefik` is passed.
