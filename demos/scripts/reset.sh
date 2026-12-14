#!/usr/bin/env bash
set -euo pipefail

if [ "${1:-}" != "--yes" ]; then
  read -r -p "Delete all demo resources (namespaces, demo pods, RBAC)? [y/N] " ans
  [ "$ans" = "y" ] || { echo "aborted"; exit 0; }
fi

kubectl delete namespace reservierung payment zelte psa-demo etcd-inspect --ignore-not-found --wait=false
kubectl delete pod reservierung reservierung-hygiene web web-nonroot web-ok --ignore-not-found
kubectl delete service reservierung --ignore-not-found
kubectl delete clusterrolebinding read-secrets --ignore-not-found
kubectl delete clusterrole secret-reader --ignore-not-found

for ns in reservierung payment zelte psa-demo etcd-inspect; do
  kubectl wait --for=delete "namespace/$ns" --timeout=180s 2>/dev/null || true
done
echo "demo resources removed. Re-apply manifests/00-namespaces.yaml to start again."
