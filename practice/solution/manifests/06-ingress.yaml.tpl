apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: reservierung
  namespace: reservierung
  annotations:
    traefik.ingress.kubernetes.io/router.entrypoints: websecure
    traefik.ingress.kubernetes.io/router.tls: "true"
    traefik.ingress.kubernetes.io/router.middlewares: reservierung-strip-reservierung@kubernetescrd
spec:
  ingressClassName: traefik
  tls:
    - hosts:
        - __HOST__
      secretName: wiesnly-tls
  rules:
    - host: __HOST__
      http:
        paths:
          - path: /reservierung
            pathType: Prefix
            backend:
              service:
                name: reservierung
                port:
                  number: 80
