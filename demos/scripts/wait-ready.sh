#!/usr/bin/env bash
set -euo pipefail

for ns in reservierung payment zelte; do
  if ! kubectl get namespace "$ns" >/dev/null 2>&1; then
    echo "namespace $ns is missing; apply manifests/00-namespaces.yaml first"
    exit 1
  fi
done

for ns in reservierung payment zelte; do
  kubectl wait --for=condition=Available deployment --all -n "$ns" --timeout=180s || true
done
kubectl wait --for=condition=Ready pod/client -n reservierung --timeout=120s 2>/dev/null || true
kubectl wait --for=condition=Ready pod/client -n zelte --timeout=120s 2>/dev/null || true

kubectl get pods -o wide | grep -E 'reservierung|payment|zelte|client' || true
