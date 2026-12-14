# Demo runbook (rke2, two EC2 nodes)

Run everything from this `demos/` directory with a kubeconfig that points at
the rke2 cluster. Work through the sections in order; the deck grows the
cluster stage by stage.

```bash
# PUBLIC IP of the node that terminates ingress. Take it from the EC2 console,
# or run `curl -s https://checkip.amazonaws.com` ON that node. Running it on
# your laptop returns your laptop's IP, which is not necessarily the node's.
export NODE_IP="203.0.113.10"
export HOST="wiesnly.${NODE_IP//./-}.nip.io"
export EMAIL="you@example.com"   # Let's Encrypt contact, set once
```

## 0 · Preflight

```bash
./scripts/preflight.sh
kubectl apply -f manifests/00-namespaces.yaml
./scripts/smoke.sh
```

Expected: nodes Ready, a CNI pod, CoreDNS, ingress + cert-manager present
(warnings are fine if you install them in section 4), `smoke` prints `http 200`.

---

## 1 · Stage 0a — a fresh cluster

### Slide 9 — who am I?

```bash
kubectl config view --minify
kubectl config view --raw --minify -o jsonpath='{..client-certificate-data}' \
  | base64 -d | openssl x509 -noout -subject -enddate
kubectl auth whoami
kubectl auth can-i --list
```

- [ ] Subject shows `CN = system:admin` and `O = system:masters`.
- [ ] `can-i --list` is `*.*` everywhere.
- [ ] Point out: rke2's admin kubeconfig is in `system:masters`, which skips
  RBAC entirely — exactly the slide's "break-glass" warning.

### Slide 10 — deploy the app

```bash
kubectl apply -f manifests/stage0/app-pod.yaml
kubectl get pod reservierung -o wide
```

- [ ] Pod Running. No ServiceAccount in the manifest — it still got `default`.

### Slide 11 — the pod's own token

```bash
kubectl exec -it reservierung -- sh
```

Inside the pod:

```sh
cd /var/run/secrets/kubernetes.io/serviceaccount
API=https://kubernetes.default.svc
curl --cacert ca.crt -H "Authorization: Bearer $(cat token)" \
  $API/api/v1/namespaces/default/pods | head -c 600; echo
exit
```

- [ ] The API answers with the pod list; the token is the `default` SA's.
- [ ] If curl is missing: `apk add --no-cache curl` first.

### Slide 12 — token hygiene

```bash
kubectl apply -f manifests/stage0/sa-hardened-pod.yaml
kubectl exec -it reservierung-hygiene -- sh
ls -l /var/run/secrets/kubernetes.io/serviceaccount
exit
```

- [ ] `ls` fails: no token mounted. The Pod is renamed
  `reservierung-hygiene` to avoid colliding with the Stage 0 Pod.

### Slides 13–14 — NodePort

```bash
kubectl apply -f manifests/stage0/service-nodeport.yaml
kubectl get svc reservierung
kubectl get endpoints reservierung
curl -s http://$NODE_IP:30080 | head -5
```

- [ ] nginx welcome page from the laptop.
- [ ] Open 30080 in the security group; NodePort listens on every node.

**Cleanup (optional, before moving on):**

```bash
kubectl delete -f manifests/stage0/service-nodeport.yaml
```

---

## 2 · Stage 0b — namespaces and escape

### Slide 15 — the cluster grows

```bash
kubectl apply -f manifests/stage0b/reservierung-deploy.yaml
kubectl apply -f manifests/stage0b/payment-deploy.yaml
kubectl apply -f manifests/stage0b/zelte-deploy.yaml
./scripts/wait-ready.sh
```

- [ ] One pod each in `reservierung`, `payment`, `zelte`, all Running.

### Slide 17 — a namespace escape

```bash
kubectl exec -n reservierung deploy/reservierung -- \
  sh -c 'curl -s -m 3 payment.payment.svc.cluster.local | head -5'

kubectl apply -f manifests/stage0b/log-peek-pod.yaml
kubectl wait --for=condition=Ready pod/log-peek -n reservierung --timeout=120s
kubectl exec -n reservierung log-peek -- ls /hostlogs
kubectl exec -n reservierung log-peek -- \
  sh -c 'tail -n 5 /hostlogs/payment_*/payment/*.log'
```

- [ ] `ls` shows `payment_*`, `reservierung_*` and `zelte_*` log directories.
- [ ] `tail` shows `payment`'s nginx access log, including the request from
  the first demo: the namespace did not protect it. The Pod mounts the node's
  `/var/log/pods` via `hostPath` on the app node.

### Slide 20 — Secrets and etcd

```bash
kubectl apply -f manifests/secrets/db-secret.yaml
kubectl get secret db -n payment -o jsonpath='{.data.password}' | base64 -d; echo
kubectl get secret db -n payment -o yaml
./scripts/etcd-secret.sh
```

- [ ] `s3cr3t` from the JSONPath: base64, not encryption.
- [ ] The etcd output still contains the password (base64), unencrypted.
- [ ] If the script cannot exec the etcd pod:

```bash
kubectl apply -f manifests/secrets/etcd-inspect-pod.yaml
kubectl logs etcd-inspect -n etcd-inspect
kubectl delete namespace etcd-inspect
```

- [ ] If the value is ciphertext, the cluster has `secrets-encryption: true`;
  that is the Stage 5 countermeasure, not this demo.

### Slide 21 — mount every Secret

```bash
kubectl apply -f manifests/secrets/peek-pod.yaml
kubectl wait --for=jsonpath='{.status.phase}'=Succeeded pod/peek -n payment --timeout=60s 2>/dev/null || true
kubectl logs peek -n payment
```

- [ ] `s3cr3t`. The Pod needed no Secret permission — only the right to be
  created in `payment`.

---

## 3 · Stage 1 — identity and RBAC

### Slide 25 — anatomy of a token

```bash
TOKEN=$(kubectl create token default --duration 10m)
echo "$TOKEN"

jq -R 'split(".")[1] | gsub("-";"+") | gsub("_";"/") | @base64d | fromjson' <<< "$TOKEN"

kubectl get --raw /.well-known/openid-configuration | jq
kubectl get --raw /openid/v1/jwks | jq

jq -R 'split(".")[0] | gsub("-";"+") | gsub("_";"/") | @base64d | fromjson' <<< "$TOKEN"

SERVER=$(kubectl config view --minify -o jsonpath='{..server}')
kubectl --kubeconfig /dev/null --server "$SERVER" \
  --insecure-skip-tls-verify --token "$TOKEN" auth whoami
```

- [ ] `iss`, `aud`, `sub`, `exp`; `kid` matches a JWKS key.
- [ ] `whoami` returns `system:serviceaccount:default:default`.
- [ ] The empty kubeconfig matters: it stops kubectl from presenting the admin
  client cert, which would win over the token.

### Slides 26–27 — roles and bindings

```bash
kubectl apply -f manifests/rbac/secret-reader-clusterrole.yaml
kubectl apply -f manifests/rbac/pod-editor-role.yaml   # illustrative slide 26

kubectl create sa demo -n reservierung --dry-run=client -o yaml | kubectl apply -f -
TOKEN=$(kubectl create token demo -n reservierung)
SERVER=$(kubectl config view --minify -o jsonpath='{..server}')
k() { kubectl --kubeconfig /dev/null --server "$SERVER" \
        --insecure-skip-tls-verify --token "$TOKEN" "$@"; }

k get secrets -n reservierung                  # Forbidden
```

RoleBinding (one namespace):

```bash
kubectl create rolebinding read-secrets -n reservierung \
  --clusterrole=secret-reader --serviceaccount=reservierung:demo \
  --dry-run=client -o yaml | kubectl apply -f -
k get secrets -n reservierung                  # ok (may be empty)
k get secrets -n payment                       # Forbidden
```

ClusterRoleBinding (everywhere):

```bash
kubectl create clusterrolebinding read-secrets \
  --clusterrole=secret-reader --serviceaccount=reservierung:demo \
  --dry-run=client -o yaml | kubectl apply -f -
k get secrets -n payment                       # ok: db is listed
k get secret db -n payment -o yaml             # the value is visible
```

- [ ] Same ClusterRole, only the binding changed: one namespace vs. all.
- [ ] `list` on Secrets returns contents, not just names.

Optional (slide 28) — the fastest review tool:

```bash
kubectl auth can-i get secrets -n payment \
  --as=jane --as-group=team-reservierung
# no: the illustrative RoleBinding only grants pods
```

**Cleanup:**

```bash
kubectl delete clusterrolebinding read-secrets --ignore-not-found
kubectl delete rolebinding read-secrets -n reservierung --ignore-not-found
kubectl delete sa demo -n reservierung --ignore-not-found
```

---

## 4 · Stage 1b — one front door with TLS

### Install ingress and cert-manager if the preflight warned

```bash
# ingress (skip if rke2-ingress-nginx is already running)
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm install ingress-nginx ingress-nginx/ingress-nginx \
  -n ingress-nginx --create-namespace \
  --set controller.kind=DaemonSet \
  --set controller.hostPort.enabled=true \
  --set controller.service.type=ClusterIP

# cert-manager
helm repo add jetstack https://charts.jetstack.io
helm repo update
helm install cert-manager jetstack/cert-manager \
  -n cert-manager --create-namespace --set crds.enabled=true
# older charts: use --set installCRDs=true instead
```

### ClusterIssuer (staging)

```bash
sed "s/EMAIL_PLACEHOLDER/$EMAIL/" \
  manifests/ingress/issuer-letsencrypt-staging.yaml | kubectl apply -f -
kubectl get clusterissuer letsencrypt-staging
```

- [ ] `READY=True`.

### Ingress with a nip.io host

```bash
echo "$HOST"
sed "s/HOST/$HOST/g" manifests/ingress/ingress.yaml | kubectl apply -f -

# Open TCP 80/443 in the security group of the node behind $NODE_IP.
kubectl get ingress -n reservierung
kubectl get certificate -n reservierung
kubectl describe certificate wiesnly-tls -n reservierung | tail -20
kubectl get order,challenge -n reservierung
```

- [ ] `Certificate wiesnly-tls` becomes `Ready=True`.
- [ ] If not: `kubectl describe challenge -n reservierung` and
  `kubectl logs -n cert-manager deploy/cert-manager`.

### Verify

```bash
curl -k -s https://$HOST/reservierung | head -5
openssl s_client -connect $HOST:443 -servername $HOST </dev/null 2>/dev/null \
  | openssl x509 -noout -subject -issuer -dates
```

- [ ] nginx page over HTTPS, issuer `(STAGING) Let's Encrypt`.
- [ ] `-k` because the staging CA is not in the trust store.

### Switch to production (optional)

```bash
sed "s/EMAIL_PLACEHOLDER/$EMAIL/" \
  manifests/ingress/issuer-letsencrypt-prod.yaml | kubectl apply -f -
kubectl annotate ingress wiesnly -n reservierung \
  cert-manager.io/cluster-issuer=letsencrypt-prod --overwrite

# if the Certificate does not reissue:
kubectl delete certificate wiesnly-tls -n reservierung
kubectl delete secret wiesnly-tls -n reservierung
```

- [ ] Production rate limits are strict; demo staging first.
- [ ] For the "encrypt inside" click, explain mTLS/WireGuard; Linkerd is out
  of scope for this pass.

---

## 5 · Stage 2 — assume breach

### Slide 33 — a shell in reservierung

```bash
kubectl exec -it -n reservierung deploy/reservierung -- sh
```

Inside:

```sh
id
curl -s -m 3 payment.payment.svc.cluster.local | head -5
cut -c1-40 /var/run/secrets/kubernetes.io/serviceaccount/token; echo

# IMDSv1
curl -s -m 3 http://169.254.169.254/latest/meta-data/iam/security-credentials/; echo

# if IMDSv2 is required (the call above returns 401):
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/iam/security-credentials/; echo
exit
```

- [ ] `uid=0(root)` — up.
- [ ] payment answers — sideways.
- [ ] Metadata returns a role/credentials (needs an IAM role attached and pod
  access to IMDS) — out.

### Slide 36 — securityContext

```bash
kubectl run web --image=nginx
kubectl wait --for=condition=Ready pod/web --timeout=120s
kubectl exec web -- id

kubectl run web-nonroot --image=nginx \
  --overrides='{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":101}}}'
sleep 5; kubectl get pod web-nonroot
kubectl logs web-nonroot

kubectl run web-ok --image=nginxinc/nginx-unprivileged \
  --overrides='{"spec":{"securityContext":{"runAsNonRoot":true}}}'
kubectl wait --for=condition=Ready pod/web-ok --timeout=120s
kubectl exec web-ok -- id
```

- [ ] `uid=0(root)`; then `CrashLoopBackOff` with
  `mkdir() "/var/cache/nginx/client_temp" failed (13: Permission denied)`;
  then `uid=101(nginx)`.

**Cleanup:**

```bash
kubectl delete pod web web-nonroot web-ok --ignore-not-found
```

### Slide 37 — Pod Security Admission

```bash
kubectl apply -f manifests/runtime/psa-namespace.yaml
kubectl apply -f manifests/runtime/restricted-test-pod.yaml
```

- [ ] Rejected:
  `violates PodSecurity "restricted:latest": privileged ...`.
- [ ] The demo uses a dedicated `psa-demo` namespace: labelling the app
  namespaces would stop stock nginx from restarting.

### Slides 38–39 — NetworkPolicy

```bash
kubectl apply -f manifests/netpol/clients.yaml
kubectl wait --for=condition=Ready pod/client -n reservierung --timeout=120s
kubectl wait --for=condition=Ready pod/client -n zelte --timeout=120s
./scripts/netpol-check.sh
```

- [ ] All `200`: flat network, including the way out.

Click 1 — lock `payment`:

```bash
kubectl apply -f manifests/netpol/1-deny-all.yaml
./scripts/netpol-check.sh
```

- [ ] `reservierung -> payment` 000, `zelte -> payment` 000,
  `reservierung -> example.com` 200.

Click 2 — open one path:

```bash
kubectl apply -f manifests/netpol/2-from-reservierung.yaml
./scripts/netpol-check.sh
```

- [ ] `reservierung -> payment` 200, `zelte -> payment` 000, internet 200.

Click 3 — close the way out. First show the DNS mistake:

```bash
kubectl apply -f - <<'YAML'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: { name: egress, namespace: reservierung }
spec:
  podSelector: {}
  policyTypes: [Egress]
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: payment
YAML
./scripts/netpol-check.sh
```

- [ ] Everything from `reservierung` is 000: even `payment.payment` no longer
  resolves.

Then add DNS and keep only the legitimate path:

```bash
kubectl apply -f manifests/netpol/3-egress.yaml
./scripts/netpol-check.sh
```

- [ ] `reservierung -> payment` 200, `zelte -> payment` 000, internet 000.
- [ ] Talking point: the attacker in `reservierung` still reaches `payment`
  because that path is legitimate; the internet is closed.

**Cleanup:**

```bash
kubectl delete networkpolicy --all -n payment
kubectl delete networkpolicy --all -n reservierung
kubectl delete pod client -n reservierung --ignore-not-found
kubectl delete pod client -n zelte --ignore-not-found
```

---

## 6 · Reset

```bash
./scripts/reset.sh
```

Removes the demo namespaces, pods, RBAC and the etcd fallback namespace.
Re-apply `manifests/00-namespaces.yaml` to start again.

---

## Appendix · Demos not covered in this pass

Spoken only, no manifests here: Kyverno registry policy (slide 43), API audit
logging (slide 50), Falco (slide 51), image scanning/signing (slides 46–48),
Linkerd mTLS (slide 31 click 2), encryption at rest (slide 52). Add them as a
second pass once the core runbook is stable.
