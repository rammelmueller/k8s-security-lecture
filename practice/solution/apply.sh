#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS="${SCRIPT_DIR}/manifests"
HOST="${HOST:-wiesnly.local}"
TRAEFIK_CHART_VERSION="${TRAEFIK_CHART_VERSION:-43.3.0}"
TRAEFIK_NAMESPACE="${TRAEFIK_NAMESPACE:-traefik}"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }

for cmd in kubectl helm openssl; do
  command -v "$cmd" >/dev/null 2>&1 || die "$cmd not found"
done

kubectl cluster-info >/dev/null 2>&1 || die "kubectl cannot reach a cluster"
if ! kubectl api-resources --api-group=admissionregistration.k8s.io --no-headers 2>/dev/null \
  | awk '$1 == "validatingadmissionpolicies" { found = 1 } END { exit !found }'; then
  die "ValidatingAdmissionPolicy is unavailable (Kubernetes >= 1.30 required)"
fi

if ! kubectl get pods -n kube-system -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' 2>/dev/null \
  | grep -Eiq 'cilium|calico|canal|kube-router|antrea|weave'; then
  printf 'warning: no known NetworkPolicy-enforcing CNI detected in kube-system\n' >&2
fi

info "Installing/upgrading Traefik ${TRAEFIK_CHART_VERSION}"
helm repo add traefik https://traefik.github.io/charts --force-update >/dev/null
helm repo update traefik >/dev/null
helm upgrade --install traefik traefik/traefik \
  --namespace "$TRAEFIK_NAMESPACE" --create-namespace \
  --version "$TRAEFIK_CHART_VERSION" \
  -f "$MANIFESTS/traefik-values.yaml" \
  --wait --timeout 5m

info "Applying namespaces, quotas and admission policy"
kubectl apply -f "$MANIFESTS/00-namespaces.yaml"
kubectl apply -f "$MANIFESTS/04-admission-policy.yaml"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

info "Generating local CA and serving certificate for ${HOST}"
openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout "$TMP_DIR/ca.key" -out "$TMP_DIR/ca.crt" \
  -days 3650 -subj "/CN=Wiesnly Practice CA" >/dev/null 2>&1

cat > "$TMP_DIR/openssl.cnf" <<EOF
[req]
distinguished_name = dn
req_extensions = ext
prompt = no

[dn]
CN = ${HOST}

[ext]
subjectAltName = DNS:${HOST}
extendedKeyUsage = serverAuth
EOF

openssl req -newkey rsa:2048 -nodes \
  -keyout "$TMP_DIR/tls.key" -out "$TMP_DIR/tls.csr" \
  -config "$TMP_DIR/openssl.cnf" >/dev/null 2>&1
openssl x509 -req -in "$TMP_DIR/tls.csr" \
  -CA "$TMP_DIR/ca.crt" -CAkey "$TMP_DIR/ca.key" -CAcreateserial \
  -out "$TMP_DIR/tls.crt" -days 365 \
  -extensions ext -extfile "$TMP_DIR/openssl.cnf" >/dev/null 2>&1

kubectl create secret generic wiesnly-tls -n reservierung \
  --type=kubernetes.io/tls \
  --from-file=tls.crt="$TMP_DIR/tls.crt" \
  --from-file=tls.key="$TMP_DIR/tls.key" \
  --from-file=ca.crt="$TMP_DIR/ca.crt" \
  --dry-run=client -o yaml | kubectl apply -f -

info "Ensuring database Secret exists in payment"
if ! kubectl get secret db -n payment >/dev/null 2>&1; then
  password="$(openssl rand -hex 24)"
  kubectl create secret generic db -n payment \
    --from-literal=password="$password" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

info "Applying RBAC, workloads and NetworkPolicies"
kubectl apply -f "$MANIFESTS/01-rbac.yaml"
kubectl apply -f "$MANIFESTS/02-apps.yaml"
kubectl apply -f "$MANIFESTS/03-networkpolicies.yaml"

info "Applying Traefik middleware and Ingress for ${HOST}"
kubectl apply -f "$MANIFESTS/05-middleware.yaml"
sed "s|__HOST__|${HOST}|g" "$MANIFESTS/06-ingress.yaml.tpl" | kubectl apply -f -

for ns in reservierung payment zelte; do
  kubectl rollout status "deployment/${ns}" -n "$ns" --timeout=180s
done

printf '\nDone. Host: %s\n' "$HOST"
printf 'Run ./verify.sh (set NODE_IP if auto-detection picks the wrong node).\n'
