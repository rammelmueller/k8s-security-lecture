#!/usr/bin/env bash
set -euo pipefail

fail=0
warn() { printf 'WARN  %s\n' "$*"; }
ok() { printf 'ok    %s\n' "$*"; }
die() { printf 'FAIL  %s\n' "$*"; fail=1; }

echo "== local tools =="
for c in kubectl jq openssl curl; do
  if command -v "$c" >/dev/null 2>&1; then ok "$c"; else die "$c not found"; fi
done
if command -v helm >/dev/null 2>&1; then
  ok "helm"
else
  warn "helm not found (only needed if ingress or cert-manager must be installed)"
fi

echo
echo "== cluster =="
if ! kubectl cluster-info >/dev/null 2>&1; then
  die "kubectl cannot reach a cluster"
  exit 1
fi
ok "context: $(kubectl config current-context 2>/dev/null || echo unknown)"
kubectl get nodes -o wide

echo
echo "== nodes ready =="
notready=$(kubectl get nodes --no-headers 2>/dev/null | awk '$2 != "Ready" {print $1}' || true)
if [ -z "$notready" ]; then
  ok "all nodes Ready"
else
  die "not Ready: $notready"
fi

echo
echo "== CNI (must enforce NetworkPolicy) =="
if kubectl get pods -n kube-system 2>/dev/null | grep -Eq 'canal|calico|cilium|flannel'; then
  ok "a CNI is running"
  kubectl get pods -n kube-system | grep -E 'canal|calico|cilium|flannel' || true
else
  die "no known CNI pods found in kube-system"
fi

echo
echo "== CoreDNS =="
if kubectl get deployment -n kube-system coredns >/dev/null 2>&1; then
  kubectl rollout status deployment/coredns -n kube-system --timeout=30s || die "CoreDNS not ready"
else
  warn "coredns deployment not found"
fi

echo
echo "== ingress controller =="
if kubectl get pods -A 2>/dev/null | grep -Eq 'ingress-nginx|traefik'; then
  ok "an ingress controller looks present"
  kubectl get pods -A | grep -E 'ingress-nginx|traefik' || true
else
  warn "none found; install one before the TLS demo (cluster/README.md)"
fi

echo
echo "== cert-manager =="
if kubectl get pods -n cert-manager >/dev/null 2>&1; then
  kubectl get pods -n cert-manager
  ok "cert-manager namespace present"
else
  warn "cert-manager not installed; install it before the TLS demo (cluster/README.md)"
fi

echo
echo "== node labels (apps use nodeSelector demo=app) =="
kubectl get nodes -L demo

echo
echo "== public IP hint (nip.io) =="
echo "Set NODE_IP to the PUBLIC IP of the ingress node (EC2 console, or run on"
echo "that node: curl -s https://checkip.amazonaws.com)."
echo "This shell's public IP is $(curl -fsS https://checkip.amazonaws.com 2>/dev/null || echo unknown);"
echo "that is not necessarily the node's IP."

echo
if [ "$fail" -ne 0 ]; then
  echo "Preflight found blocking problems."
  exit 1
fi
echo "Preflight passed (warnings above are not blocking)."
