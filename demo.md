# Demos

Commands for the live demos, in slide order. All demos run against a local
[kind](https://kind.sigs.k8s.io/) cluster with the default name `kind`.

## Anatomy of a token (after "OIDC for human identities")

Shows what an OIDC-style token looks like without setting up an identity
provider: Kubernetes issues ServiceAccount tokens as signed JWTs and publishes
the matching discovery document and signing keys, just like an IdP.

1. Get a short-lived token for the `default` ServiceAccount:

   ```bash
   TOKEN=$(kubectl create token default --duration 10m)
   echo "$TOKEN"
   ```

   Show the raw form: three base64url parts separated by dots
   (header.payload.signature).

2. Decode the payload (the middle part of the JWT, base64url-encoded). Point
   out `iss`, `aud`, `sub`, `exp` and the `kubernetes.io` claims:

   ```bash
   jq -R 'split(".")[1] | gsub("-";"+") | gsub("_";"/")
     | @base64d | fromjson' <<< "$TOKEN"
   ```

   Anyone can decode it, so it is not secret-proof; the signature only makes
   it tamper-proof. Decode locally, never paste real tokens into jwt.io.
   (Needs jq ≥ 1.7 for unpadded base64.)

3. Show where verifiers get the signing keys. An external IdP publishes the
   same two documents; the API server fetches them once and caches the keys:

   ```bash
   kubectl get --raw /.well-known/openid-configuration | jq
   kubectl get --raw /openid/v1/jwks | jq
   ```

   Match the `kid` in the token header to a key in the JWKS:

   ```bash
   jq -R 'split(".")[0] | gsub("-";"+") | gsub("_";"/")
     | @base64d | fromjson' <<< "$TOKEN"
   ```

4. Let the API server map the claims to a user and groups (step 4 in the
   diagram):

   ```bash
   SERVER=$(kubectl config view --minify -o jsonpath='{..server}')
   kubectl --kubeconfig /dev/null --server "$SERVER" \
     --insecure-skip-tls-verify --token "$TOKEN" auth whoami
   ```

   The empty kubeconfig matters: the normal kind (or AKS admin) kubeconfig
   carries a client certificate. kubectl would present it in the TLS
   handshake, the API server's certificate authenticator wins, and `whoami`
   shows `kubernetes-admin` instead of the token's identity. Optional aside:
   run `kubectl auth whoami --token "$TOKEN"` first to show exactly that.

   Expected: username `system:serviceaccount:default:default`, groups
   `system:serviceaccounts`, `system:serviceaccounts:default`,
   `system:authenticated`.

**Framing:** same mechanism as OIDC, but here Kubernetes is the issuer. What
the demo does not show is the login itself (browser, MFA, refresh token), and
a real IdP token carries `email` and `groups` claims instead of a
`system:serviceaccount:…` subject.

## Roles and bindings (on "RBAC roles and bindings")

Goal: the same ClusterRole, bound two ways, gives a ServiceAccount token
access to Secrets in one namespace or in all of them.

**Before the lecture:**

```bash
kubectl create namespace reservierung     # if not there yet
kubectl create namespace payment          # with Secret db from the Secrets demo
kubectl create clusterrole secret-reader --verb=get,list --resource=secrets
SERVER=$(kubectl config view --minify -o jsonpath='{..server}')
```

**Live:**

1. A fresh identity with no rights. The helper uses an empty kubeconfig so
   that kubectl sends only the token, not the admin client certificate (see
   the token demo).

   ```bash
   kubectl create sa demo -n reservierung
   TOKEN=$(kubectl create token demo -n reservierung)
   k() { kubectl --kubeconfig /dev/null --server "$SERVER" \
           --insecure-skip-tls-verify --token "$TOKEN" "$@"; }
   k get secrets -n reservierung      # Forbidden
   ```

2. RoleBinding: the ClusterRole applies in this one namespace only.

   ```bash
   kubectl create rolebinding read-secrets -n reservierung \
     --clusterrole=secret-reader --serviceaccount=reservierung:demo
   k get secrets -n reservierung      # ok (may be empty)
   k get secrets -n payment           # Forbidden
   ```

3. ClusterRoleBinding: the same ClusterRole, now in every namespace.

   ```bash
   kubectl create clusterrolebinding read-secrets \
     --clusterrole=secret-reader --serviceaccount=reservierung:demo
   k get secrets -n payment           # ok: db is listed
   ```

   Optional: `k get secret db -n payment -o yaml` shows the value, which
   makes the "list returns contents" trap on the next slide concrete.

**Point to make:** the role did not change, only the binding. Where a
binding lives decides where the rights apply. The token itself never
changed either: RBAC is looked up per request (cell 3 in the matrix, Role +
ClusterRoleBinding, is rejected by the API server: a ClusterRoleBinding can
only reference a ClusterRole).

**Cleanup:**

```bash
kubectl delete clusterrolebinding read-secrets
kubectl delete rolebinding read-secrets -n reservierung
kubectl delete sa demo -n reservierung
```

## Root in the container (on "Up: hardening with securityContext")

Goal: the stock nginx image runs as root; forbidding root breaks it, and
the reason shows up in the logs. An image built for non-root just works.

**Live:**

1. nginx as usual runs as root.

   ```bash
   kubectl run web --image=nginx
   kubectl exec web -- id             # uid=0(root) gid=0(root)
   ```

2. The same image with root forbidden. `runAsUser: 101` (nginx's own user)
   lets the container start, so the failure is in the app and shows up in
   the logs.

   ```bash
   kubectl run web-nonroot --image=nginx \
     --overrides='{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":101}}}'
   kubectl get pod web-nonroot        # CrashLoopBackOff
   kubectl logs web-nonroot           # mkdir() "/var/cache/nginx/client_temp" failed (13: Permission denied)
   ```

   Variant: leave out `runAsUser`. The kubelet then refuses to start the
   container at all (`CreateContainerConfigError`, "container has
   runAsNonRoot and image will run as root"). That shows in
   `kubectl describe pod`, not in the logs.

3. An image built for it.

   ```bash
   kubectl run web-ok --image=nginxinc/nginx-unprivileged \
     --overrides='{"spec":{"securityContext":{"runAsNonRoot":true}}}'
   kubectl get pod web-ok             # Running
   kubectl exec web-ok -- id          # uid=101(nginx)
   ```

**Point to make:** `runAsNonRoot` costs nothing at runtime, but the image
has to be built for it. That is a fix in the Dockerfile, not in the cluster.

**Cleanup:**

```bash
kubectl delete pod web web-nonroot web-ok
```

## NetworkPolicy (on "Sideways and out: three policies")

Goal: the flat pod network, then three policies, one per click: lock
`payment`, open the one legitimate path, close the way out of `reservierung`.

**Cluster with Cilium** (kind's default CNI is replaced; this cluster works
for all other demos too):

```bash
cat > kind-cilium.yaml <<'YAML'
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  disableDefaultCNI: true
nodes:
  - role: control-plane
  - role: worker
YAML
kind create cluster --config kind-cilium.yaml
cilium install
cilium status --wait
cilium hubble enable            # optional: watch drops live
```

**Before the lecture:** stand-in workloads (nginx as `payment`, curl pods as
the clients):

```bash
for ns in reservierung payment zelte; do kubectl create namespace $ns; done
kubectl create deployment payment -n payment --image=nginx --port=80
kubectl expose deployment payment -n payment --port=80
for ns in reservierung zelte; do
  kubectl run client -n $ns --image=curlimages/curl --command -- sleep infinity
done
c() { kubectl exec -n "$1" client -- curl -s -m 3 -o /dev/null -w "%{http_code}\n" "$2"; }
```

**Live:**

0. Flat network: everything answers.

   ```bash
   c reservierung payment.payment     # 200
   c zelte payment.payment            # 200
   c reservierung example.com         # 200 (the way out)
   ```

1. Lock `payment` (click 1).

   ```bash
   kubectl apply -f - <<'YAML'
   apiVersion: networking.k8s.io/v1
   kind: NetworkPolicy
   metadata: { name: deny-all, namespace: payment }
   spec:
     podSelector: {}
     policyTypes: [Ingress, Egress]
   YAML
   c reservierung payment.payment     # 000: timeout, even the legit caller
   c zelte payment.payment            # 000
   ```

2. Open one path (click 2). Policies add up: deny-all stays, this one adds an
   allow.

   ```bash
   kubectl apply -f - <<'YAML'
   apiVersion: networking.k8s.io/v1
   kind: NetworkPolicy
   metadata: { name: from-reservierung, namespace: payment }
   spec:
     podSelector: {}
     policyTypes: [Ingress]
     ingress:
       - from:
           - namespaceSelector:
               matchLabels:
                 kubernetes.io/metadata.name: reservierung
   YAML
   c reservierung payment.payment     # 200
   c zelte payment.payment            # 000
   ```

3. Close the way out (click 3). First apply it **without** the DNS rule to
   show the classic mistake, then with it.

   ```bash
   kubectl apply -f - <<'YAML'
   apiVersion: networking.k8s.io/v1
   kind: NetworkPolicy
   metadata: { name: egress, namespace: reservierung }
   spec:
     podSelector: {}
     policyTypes: [Egress]
     egress:
       - to:
           - namespaceSelector:
               matchLabels:
                 kubernetes.io/metadata.name: payment
   YAML
   c reservierung payment.payment     # 000: the name no longer resolves

   kubectl apply -f - <<'YAML'
   apiVersion: networking.k8s.io/v1
   kind: NetworkPolicy
   metadata: { name: egress, namespace: reservierung }
   spec:
     podSelector: {}
     policyTypes: [Egress]
     egress:
       - to:
           - namespaceSelector:
               matchLabels:
                 kubernetes.io/metadata.name: kube-system
             podSelector:
               matchLabels:
                 k8s-app: kube-dns
         ports:
           - { port: 53, protocol: UDP }
           - { port: 53, protocol: TCP }
       - to:
           - namespaceSelector:
               matchLabels:
                 kubernetes.io/metadata.name: payment
   YAML
   c reservierung payment.payment     # 200
   c reservierung example.com         # 000: the way out is closed
   ```

   Optional, in a second terminal: `cilium hubble port-forward &` and
   `hubble observe --verdict DROPPED -f` shows each blocked connection.

**Point to make:** the attacker in `reservierung` still reaches `payment`,
because that path is legitimate. NetworkPolicy keeps traffic to the intended
paths; `zelte` and the internet are out. Both ends have to allow a
connection: egress from `reservierung` and ingress to `payment`.

**Cleanup:**

```bash
kubectl delete networkpolicy --all -n payment
kubectl delete networkpolicy --all -n reservierung
kubectl delete pod client -n reservierung
kubectl delete pod client -n zelte
```
