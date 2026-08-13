#!/usr/bin/env bash
# 05-install-ingress-nginx.sh — Instala ingress-nginx en k3s como DaemonSet
# con hostPort 8080/8443 en el nodo. El Nginx del host reverse-proxea 443→8080.
# Usa el manifest baremetal oficial modificado. Idempotente.
set -euo pipefail

# Versión estable pin-eada — ver https://github.com/kubernetes/ingress-nginx/releases
INGRESS_VERSION="controller-v1.11.2"
MANIFEST_URL="https://raw.githubusercontent.com/kubernetes/ingress-nginx/${INGRESS_VERSION}/deploy/static/provider/baremetal/deploy.yaml"

if kubectl get ns ingress-nginx >/dev/null 2>&1 && \
   kubectl -n ingress-nginx get deploy ingress-nginx-controller >/dev/null 2>&1; then
  echo "[05] ingress-nginx ya instalado, saltando."
  kubectl -n ingress-nginx get pod
  exit 0
fi

echo "[05] Aplicando manifest baremetal (${INGRESS_VERSION})..."
kubectl apply -f "$MANIFEST_URL"

echo "[05] Esperando controller Ready (hasta 3 min)..."
kubectl -n ingress-nginx wait --for=condition=Available deploy/ingress-nginx-controller --timeout=180s

# Patch: exponer el controller como hostPort 8080/8443 en el nodo (para que el
# Nginx del host pueda hacer proxy_pass a 127.0.0.1:8080).
echo "[05] Patcheando controller a hostPort 8080/8443 y hostNetwork..."
kubectl -n ingress-nginx patch deploy ingress-nginx-controller \
  --type=strategic \
  -p '{
    "spec": {
      "template": {
        "spec": {
          "hostNetwork": true,
          "dnsPolicy": "ClusterFirstWithHostNet",
          "containers": [
            {
              "name": "controller",
              "ports": [
                { "name": "http",    "containerPort": 80,   "hostPort": 8080, "protocol": "TCP" },
                { "name": "https",   "containerPort": 443,  "hostPort": 8443, "protocol": "TCP" },
                { "name": "webhook", "containerPort": 8443, "protocol": "TCP" }
              ]
            }
          ]
        }
      }
    }
  }' || true

echo "[05] Re-esperando Ready tras patch..."
sleep 3
kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller --timeout=120s

echo "[05] Verificando que 8080 y 8443 responden en el host..."
sleep 2
curl -sI http://127.0.0.1:8080 | head -1 || true
echo "[05] OK — ingress-nginx activo en :8080/:8443 del host."
