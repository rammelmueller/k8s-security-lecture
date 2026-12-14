# Assignment: A reasonably secure Wiesnly cluster

This is an exercise to get reasonably familiar with the security controls of Kubernetes. You get a bare cluster with an admin kubeconfig: no ingress, no policies, no network rules, no other users.

Create on the cluster, entirely as code in a git repository (plain YAML/Kustomize/Helm plus one apply command), the following setup:

- Three namespaces `reservierung`, `payment`, `zelte` running the Wiesnly services; `payment` has a database Secret.
- Every workload has its own ServiceAccount, `default` has no rights, and no token is mounted where the app does not call the API.
- `reservierung` may call `payment` but cannot read its Secret. Create a namespaced developer identity for `reservierung` (short-lived token/kubeconfig is fine) and prove it cannot read Secrets or create pods in `payment`, or touch cluster-scoped resources. Do not hand out `admin.conf`.
- Only `reservierung` is reachable from outside, through one maintained ingress controller (Traefik or Envoy Gateway — not the retired ingress-nginx) with TLS. App Services are `ClusterIP`; the ingress controller is the only NodePort/LoadBalancer.
- All app pods satisfy Pod Security `restricted` and are hardened: non-root, no privilege escalation, drop `ALL` capabilities, seccomp `RuntimeDefault`, read-only root filesystem (`emptyDir` where the app writes). Enforce PSS, quotas and LimitRange per namespace.
- Default-deny NetworkPolicies for ingress and egress in all app namespaces. DNS works; `reservierung → payment:80` works; `zelte → payment`, `zelte → reservierung` and app pods → internet do not. If the CNI silently ignores NetworkPolicies, install one that enforces them.
- Pin all images by digest and add an admission policy (Kyverno or ValidatingAdmissionPolicy) rejecting unpinned images or images outside an allowlist.
- No kubeconfigs, tokens or real credentials in git; `./apply.sh` works from a clean cluster.

Test at least (commands + outputs in README):

- `curl https://<host>/reservierung` works, HTTP redirects to HTTPS, no app NodePort exists.
- `reservierung` reaches `payment`; `zelte` does not; `reservierung` cannot reach the internet.
- A privileged/root pod in `payment` is rejected; a pod trying to mount another namespace's Secret or use `hostPath` is rejected.
- `kubectl auth can-i` as the team identity matches the matrix above.
