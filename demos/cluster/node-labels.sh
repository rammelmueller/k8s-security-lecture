#!/usr/bin/env bash
set -euo pipefail

# Keep workloads on the agent so the escape pod and payment end up on the
# same node, and platform components on the server.
mapfile -t SERVERS < <(kubectl get nodes -l node-role.kubernetes.io/control-plane -o name)
if [ "${#SERVERS[@]}" -eq 0 ]; then
  # Older clusters use the master label.
  mapfile -t SERVERS < <(kubectl get nodes -l node-role.kubernetes.io/master -o name)
fi
mapfile -t AGENTS < <(kubectl get nodes -l '!node-role.kubernetes.io/control-plane,!node-role.kubernetes.io/master' -o name)

if [ "${#SERVERS[@]}" -eq 0 ]; then
  echo "No control-plane node found." >&2
  exit 1
fi

for n in "${SERVERS[@]}"; do
  kubectl label "$n" demo=infra --overwrite
done

if [ "${#AGENTS[@]}" -gt 0 ]; then
  for n in "${AGENTS[@]}"; do
    kubectl label "$n" demo=app --overwrite
  done
else
  echo "No dedicated agent found; labelling the server as demo=app too."
  for n in "${SERVERS[@]}"; do
    kubectl label "$n" demo=app --overwrite
  done
fi

kubectl get nodes -L demo
