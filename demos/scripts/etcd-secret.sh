#!/usr/bin/env bash
set -euo pipefail

# Read a Secret straight from rke2's etcd and show that the value is only
# base64-encoded. Defaults to the payment/db Secret from the deck.
NS=${1:-payment}
NAME=${2:-db}
CERT_DIR=${CERT_DIR:-/var/lib/rancher/rke2/server/tls/etcd}

POD=$(kubectl -n kube-system get pods -l component=etcd -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
if [ -z "${POD:-}" ]; then
  echo "No etcd pod with label component=etcd found. Is this the rke2 server?"
  kubectl -n kube-system get pods | grep -i etcd || true
  exit 1
fi
echo "etcd pod: $POD"
echo "reading /registry/secrets/$NS/$NAME"
echo

ETCDCTL=""
for candidate in etcdctl /usr/local/bin/etcdctl /bin/etcdctl; do
  if kubectl -n kube-system exec "$POD" -- "$candidate" version >/dev/null 2>&1; then
    ETCDCTL="$candidate"
    break
  fi
done
if [ -z "$ETCDCTL" ]; then
  echo "etcdctl is not runnable inside $POD."
  echo "Fallback:"
  echo "  kubectl apply -f manifests/secrets/etcd-inspect-pod.yaml"
  echo "  kubectl logs etcd-inspect -n etcd-inspect"
  exit 1
fi

OUT=$(kubectl -n kube-system exec "$POD" -- "$ETCDCTL" \
  --endpoints=https://127.0.0.1:2379 \
  --cacert="$CERT_DIR/server-ca.crt" \
  --cert="$CERT_DIR/server-client.crt" \
  --key="$CERT_DIR/server-client.key" \
  get "/registry/secrets/$NS/$NAME" --print-value-only)

if printf '%s' "$OUT" | grep -qa 'k8s:enc:'; then
  echo "NOTE: the stored value is encrypted at rest (rke2 secrets-encryption is on)."
  echo "      Disable it for the plaintext-etcd slide."
  echo
fi

if command -v strings >/dev/null 2>&1; then
  printf '%s\n' "$OUT" | strings
else
  printf '%s\n' "$OUT" | tr -c '[:print:]\n' '\n'
fi

echo
echo "The password appears base64-encoded (czNjcjN0 = s3cr3t), not encrypted."
