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
