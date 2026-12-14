#!/usr/bin/env bash
set -euo pipefail

kubectl run smoke --image=nginx:1.27-alpine --restart=Never
trap 'kubectl delete pod smoke --ignore-not-found >/dev/null 2>&1' EXIT

kubectl wait --for=condition=Ready pod/smoke --timeout=120s
kubectl exec smoke -- sh -c 'apk add --no-cache curl >/dev/null 2>&1 || true; curl -s -o /dev/null -w "http %{http_code}\n" http://localhost'
