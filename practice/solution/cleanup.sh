#!/usr/bin/env bash
set -euo pipefail

REMOVE_TRAEFIK=0
case "${1:-}" in
  --traefik) REMOVE_TRAEFIK=1 ;;
  "") ;;
  *)
    echo "usage: $0 [--traefik]" >&2
    exit 2
    ;;
esac

kubectl delete validatingadmissionpolicybinding wiesnly-images --ignore-not-found
kubectl delete validatingadmissionpolicy wiesnly-images --ignore-not-found
kubectl delete namespace reservierung payment zelte --ignore-not-found --timeout=180s

if [ "$REMOVE_TRAEFIK" -eq 1 ]; then
  helm uninstall traefik -n traefik >/dev/null 2>&1 || true
  kubectl delete namespace traefik --ignore-not-found --timeout=180s
fi

echo "Solution resources removed."
