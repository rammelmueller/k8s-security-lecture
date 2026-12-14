SHELL := bash
.PHONY: help preflight labels ns stage0 stage0b secrets rbac ingress psa netpol smoke reset

help:
	@echo "targets: preflight labels ns stage0 stage0b secrets rbac ingress psa netpol smoke reset"

preflight:
	./scripts/preflight.sh

labels:
	./cluster/node-labels.sh

ns:
	kubectl apply -f manifests/00-namespaces.yaml

stage0: ns
	kubectl apply -f manifests/stage0/app-pod.yaml

stage0b: ns
	kubectl apply -f manifests/stage0b/reservierung-deploy.yaml
	kubectl apply -f manifests/stage0b/payment-deploy.yaml
	kubectl apply -f manifests/stage0b/zelte-deploy.yaml
	./scripts/wait-ready.sh

secrets:
	kubectl apply -f manifests/secrets/db-secret.yaml
	kubectl apply -f manifests/secrets/peek-pod.yaml

rbac:
	kubectl apply -f manifests/rbac/secret-reader-clusterrole.yaml
	kubectl apply -f manifests/rbac/pod-editor-role.yaml

ingress:
	@test -n "$${EMAIL}" || { echo "set EMAIL=you@example.com"; exit 1; }
	@test -n "$${HOST}" || { echo "set HOST=wiesnly.<dashed-ip>.nip.io"; exit 1; }
	sed "s/EMAIL_PLACEHOLDER/$${EMAIL}/" manifests/ingress/issuer-letsencrypt-staging.yaml | kubectl apply -f -
	sed "s/HOST/$${HOST}/g" manifests/ingress/ingress.yaml | kubectl apply -f -

psa:
	kubectl apply -f manifests/runtime/psa-namespace.yaml

netpol:
	kubectl apply -f manifests/netpol/1-deny-all.yaml
	kubectl apply -f manifests/netpol/2-from-reservierung.yaml
	kubectl apply -f manifests/netpol/3-egress.yaml

smoke:
	./scripts/smoke.sh

reset:
	./scripts/reset.sh
