#!/usr/bin/env bash
set -euo pipefail

# 200 = the path is allowed, 000 = blocked or timed out.
c() {
  local ns=$1 url=$2
  printf '%-14s -> %-28s ' "$ns" "$url"
  kubectl exec -n "$ns" client -- curl -s -m 3 -o /dev/null -w '%{http_code}\n' "$url" 2>/dev/null || true
}

echo "expect 200 = allowed, 000 = blocked/timeout"
c reservierung payment.payment
c zelte payment.payment
c reservierung example.com
