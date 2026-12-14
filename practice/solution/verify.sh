#!/usr/bin/env bash
set -euo pipefail

PASS=0
FAIL=0

pass() { printf 'PASS  %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf 'FAIL  %s\n' "$1" >&2; FAIL=$((FAIL + 1)); }

kubectl cluster-info >/dev/null 2>&1 || { echo "error: kubectl cannot reach a cluster" >&2; exit 2; }
command -v curl >/dev/null 2>&1 || { echo "error: curl not found" >&2; exit 2; }

if [ -z "${HOST:-}" ]; then
  HOST="$(kubectl get ingress reservierung -n reservierung -o jsonpath='{.spec.rules[0].host}' 2>/dev/null || true)"
  HOST="${HOST:-wiesnly.local}"
fi

if [ -z "${NODE_IP:-}" ]; then
  traefik_node="$(kubectl get pods -n traefik -o jsonpath='{range .items[*]}{.spec.nodeName}{"\n"}{end}' 2>/dev/null | head -n 1 || true)"
  if [ -n "$traefik_node" ]; then
    NODE_IP="$(kubectl get node "$traefik_node" -o jsonpath='{.status.addresses[?(@.type=="ExternalIP")].address}' 2>/dev/null || true)"
    if [ -z "$NODE_IP" ]; then
      NODE_IP="$(kubectl get node "$traefik_node" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null || true)"
    fi
  fi
fi
if [ -z "${NODE_IP:-}" ]; then
  echo "error: set NODE_IP to a node IP on which Traefik is listening on 80/443" >&2
  exit 2
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "== Front door / TLS =="
if kubectl get secret wiesnly-tls -n reservierung -o go-template='{{index .data "ca.crt"}}' 2>/dev/null \
  | base64 -d > "$TMP_DIR/ca.crt" && [ -s "$TMP_DIR/ca.crt" ]; then
  redirect_code="$(curl -sS -m 10 -o /dev/null -w '%{http_code}' --resolve "${HOST}:80:${NODE_IP}" "http://${HOST}/reservierung" || true)"
  redirect_url="$(curl -sS -m 10 -o /dev/null -w '%{redirect_url}' --resolve "${HOST}:80:${NODE_IP}" "http://${HOST}/reservierung" || true)"
  case "$redirect_code" in
    301|302|307|308) pass "HTTP redirects to HTTPS (${redirect_code})" ;;
    *) fail "HTTP redirects to HTTPS (got ${redirect_code:-no response})" ;;
  esac
  case "$redirect_url" in
    https://*) pass "redirect points to HTTPS (${redirect_url})" ;;
    *) fail "redirect points to HTTPS (got ${redirect_url:-empty})" ;;
  esac

  https_code="$(curl -sS -m 10 -o /dev/null -w '%{http_code}' --cacert "$TMP_DIR/ca.crt" \
    --resolve "${HOST}:443:${NODE_IP}" "https://${HOST}/reservierung" || true)"
  if [ "$https_code" = "200" ]; then
    pass "HTTPS /reservierung returns 200"
  else
    fail "HTTPS /reservierung returns 200 (got ${https_code:-no response})"
  fi
else
  fail "TLS Secret reservierung/wiesnly-tls with ca.crt exists"
fi

for ns in reservierung payment zelte; do
  types="$(kubectl get svc -n "$ns" -o jsonpath='{range .items[*]}{.metadata.name}={.spec.type}{" "}{end}' 2>/dev/null || true)"
  if [ -n "$types" ] && ! printf '%s' "$types" | grep -Eq 'NodePort|LoadBalancer'; then
    pass "${ns} Services are all ClusterIP"
  else
    fail "${ns} Services are all ClusterIP (got ${types:-none})"
  fi
done

traefik_hostports="$(kubectl get daemonset -n traefik -o jsonpath='{range .items[*]}{range .spec.template.spec.containers[*]}{range .ports[*]}{.hostPort}{" "}{end}{end}{end}' 2>/dev/null || true)"
if printf '%s' "$traefik_hostports" | grep -Eq '(^|[[:space:]])80([[:space:]]|$)' \
  && printf '%s' "$traefik_hostports" | grep -Eq '(^|[[:space:]])443([[:space:]]|$)'; then
  pass "Traefik exposes host ports 80/443"
else
  fail "Traefik exposes host ports 80/443 (got ${traefik_hostports:-none})"
fi

echo
echo "== Namespaces / policy / quotas =="
for ns in reservierung payment zelte; do
  enforce="$(kubectl get namespace "$ns" -o go-template='{{index .metadata.labels "pod-security.kubernetes.io/enforce"}}' 2>/dev/null || true)"
  if [ "$enforce" = "restricted" ]; then
    pass "${ns} enforces Pod Security restricted"
  else
    fail "${ns} enforces Pod Security restricted (got ${enforce:-unset})"
  fi
  if kubectl get resourcequota -n "$ns" --no-headers 2>/dev/null | grep -q .; then
    pass "${ns} has a ResourceQuota"
  else
    fail "${ns} has a ResourceQuota"
  fi
  if kubectl get limitrange -n "$ns" --no-headers 2>/dev/null | grep -q .; then
    pass "${ns} has a LimitRange"
  else
    fail "${ns} has a LimitRange"
  fi
  images="$(kubectl get deployment -n "$ns" -o jsonpath='{range .items[*].spec.template.spec.containers[*]}{.image}{"\n"}{end}' 2>/dev/null || true)"
  if [ -n "$images" ] && ! printf '%s\n' "$images" | grep -q -v '@sha256:'; then
    pass "${ns} image is pinned by digest"
  else
    fail "${ns} image is pinned by digest"
  fi
  token_automount="$(kubectl get pod -n "$ns" -l "app=${ns}" -o jsonpath='{.items[0].spec.automountServiceAccountToken}' 2>/dev/null || true)"
  if [ "$token_automount" = "false" ]; then
    pass "${ns} pod does not automount a ServiceAccount token"
  else
    fail "${ns} pod does not automount a ServiceAccount token (got ${token_automount:-unset})"
  fi
done

echo
echo "== Admission rejections =="
reject_check() {
  local desc="$1" pattern="$2"
  local manifest="$TMP_DIR/manifest.yaml" errfile="$TMP_DIR/rejection.err"
  cat > "$manifest"
  if kubectl apply --dry-run=server -f "$manifest" >/dev/null 2>"$errfile"; then
    fail "$desc (was admitted)"
  elif grep -qiE "$pattern" "$errfile"; then
    pass "$desc"
  else
    fail "$desc (unexpected error: $(tr '\n' ' ' < "$errfile" | cut -c1-180))"
  fi
}

reject_check "privileged pod in payment is rejected" "violates PodSecurity" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: bad-privileged
  namespace: payment
spec:
  securityContext:
    runAsNonRoot: true
    seccompProfile: { type: RuntimeDefault }
  containers:
    - name: c
      image: ghcr.io/nginxinc/nginx-unprivileged@sha256:e234d4f7e346c098f7b22245690372382aded5be988611eb2c53ae62231eece7
      securityContext:
        privileged: true
        allowPrivilegeEscalation: false
        capabilities: { drop: [ALL] }
      resources:
        requests: { cpu: 50m, memory: 64Mi }
        limits: { cpu: 100m, memory: 128Mi }
YAML

reject_check "root pod in payment is rejected" "violates PodSecurity" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: bad-root
  namespace: payment
spec:
  containers:
    - name: c
      image: ghcr.io/nginxinc/nginx-unprivileged@sha256:e234d4f7e346c098f7b22245690372382aded5be988611eb2c53ae62231eece7
      securityContext:
        runAsNonRoot: false
        runAsUser: 0
        allowPrivilegeEscalation: false
        capabilities: { drop: [ALL] }
        seccompProfile: { type: RuntimeDefault }
      resources:
        requests: { cpu: 50m, memory: 64Mi }
        limits: { cpu: 100m, memory: 128Mi }
YAML

reject_check "hostPath pod in payment is rejected" "violates PodSecurity" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: bad-hostpath
  namespace: payment
spec:
  securityContext:
    runAsNonRoot: true
    seccompProfile: { type: RuntimeDefault }
  containers:
    - name: c
      image: ghcr.io/nginxinc/nginx-unprivileged@sha256:e234d4f7e346c098f7b22245690372382aded5be988611eb2c53ae62231eece7
      securityContext:
        allowPrivilegeEscalation: false
        capabilities: { drop: [ALL] }
      volumeMounts:
        - { name: host, mountPath: /host }
      resources:
        requests: { cpu: 50m, memory: 64Mi }
        limits: { cpu: 100m, memory: 128Mi }
  volumes:
    - name: host
      hostPath: { path: /etc }
YAML

reject_check "unpinned image is rejected by admission policy" "pinned by digest" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: bad-unpinned
  namespace: reservierung
spec:
  securityContext:
    runAsNonRoot: true
    seccompProfile: { type: RuntimeDefault }
  containers:
    - name: c
      image: ghcr.io/nginxinc/nginx-unprivileged:1.27-alpine
      securityContext:
        allowPrivilegeEscalation: false
        capabilities: { drop: [ALL] }
      resources:
        requests: { cpu: 50m, memory: 64Mi }
        limits: { cpu: 100m, memory: 128Mi }
YAML

reject_check "image outside allowlist is rejected by admission policy" "allowlist" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: bad-registry
  namespace: reservierung
spec:
  securityContext:
    runAsNonRoot: true
    seccompProfile: { type: RuntimeDefault }
  containers:
    - name: c
      image: docker.io/library/nginx@sha256:0000000000000000000000000000000000000000000000000000000000000000
      securityContext:
        allowPrivilegeEscalation: false
        capabilities: { drop: [ALL] }
      resources:
        requests: { cpu: 50m, memory: 64Mi }
        limits: { cpu: 100m, memory: 128Mi }
YAML

echo
echo "== NetworkPolicy =="
code="$(kubectl exec -n reservierung deploy/reservierung -- curl -sS -m 5 -o /dev/null -w '%{http_code}' \
  http://payment.payment.svc.cluster.local 2>/dev/null || true)"
if [ "$code" = "200" ]; then
  pass "reservierung reaches payment"
else
  fail "reservierung reaches payment (got ${code:-no response})"
fi

expect_blocked() {
  local desc="$1" ns="$2" url="$3"
  if kubectl exec -n "$ns" "deploy/${ns}" -- curl -sS -m 3 -o /dev/null "$url" >/dev/null 2>&1; then
    fail "$desc (connection succeeded)"
  else
    pass "$desc"
  fi
}
expect_blocked "zelte cannot reach payment" zelte http://payment.payment.svc.cluster.local
expect_blocked "zelte cannot reach reservierung" zelte http://reservierung.reservierung.svc.cluster.local
expect_blocked "reservierung cannot reach the internet" reservierung http://example.com

if kubectl exec -n zelte deploy/zelte -- nslookup payment.payment.svc.cluster.local >/dev/null 2>&1; then
  pass "DNS resolution works inside app pods"
else
  fail "DNS resolution works inside app pods"
fi

echo
echo "== RBAC / Secrets =="
if kubectl get secret db -n payment >/dev/null 2>&1; then
  pass "payment Secret db exists"
else
  fail "payment Secret db exists"
fi

server="$(kubectl config view --minify -o jsonpath='{..server}')"
token="$(kubectl create token developer -n reservierung --duration=10m)"
dev() {
  kubectl --kubeconfig /dev/null --server "$server" --insecure-skip-tls-verify --token "$token" "$@"
}

if dev auth can-i get pods -n reservierung --quiet; then
  pass "developer can get pods in reservierung"
else
  fail "developer can get pods in reservierung"
fi
if dev get pods -n reservierung >/dev/null 2>&1; then
  pass "developer token can list pods in reservierung"
else
  fail "developer token can list pods in reservierung"
fi
if dev auth can-i get secrets -n payment --quiet; then
  fail "developer cannot get secrets in payment (can-i says allowed)"
else
  pass "developer cannot get secrets in payment"
fi
if dev get secrets -n payment >/dev/null 2>&1; then
  fail "developer token cannot read Secrets in payment"
else
  pass "developer token cannot read Secrets in payment"
fi
if dev auth can-i create pods -n payment --quiet; then
  fail "developer cannot create pods in payment (can-i says allowed)"
else
  pass "developer cannot create pods in payment"
fi
if dev auth can-i get nodes --quiet; then
  fail "developer cannot read cluster-scoped Nodes"
else
  pass "developer cannot read cluster-scoped Nodes"
fi
if dev auth can-i create clusterrolebindings --quiet; then
  fail "developer cannot create ClusterRoleBindings"
else
  pass "developer cannot create ClusterRoleBindings"
fi
if kubectl auth can-i get secrets -n payment --as=system:serviceaccount:payment:default --quiet; then
  fail "default ServiceAccount has no Secret rights"
else
  pass "default ServiceAccount has no Secret rights"
fi
if kubectl auth can-i get secrets -n payment --as=system:serviceaccount:reservierung:reservierung --quiet; then
  fail "reservierung ServiceAccount cannot read payment Secrets"
else
  pass "reservierung ServiceAccount cannot read payment Secrets"
fi

echo
printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
