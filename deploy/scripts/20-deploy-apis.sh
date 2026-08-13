#!/usr/bin/env bash
# 20-deploy-apis.sh — Build local de las 3 imágenes → import a containerd de
# k3s → apply de los Deployments/Services/Ingress. Idempotente.
#
# Requiere: docker instalado, k3s corriendo, kubectl accesible, ingress-nginx
# ya instalado (correr 05-install-ingress-nginx.sh antes).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SRC_DIR="$REPO_ROOT/source"
K8S_DIR="$REPO_ROOT/deploy/k8s"

APIS=(catalog-api customers-api orders-api)
TAG="v1"

# ---- 1) Build ----
for api in "${APIS[@]}"; do
  img="cafeboreal/${api}:${TAG}"
  echo "[20] Build $img ..."
  docker build -t "$img" "$SRC_DIR/$api"
done

# ---- 2) Import a containerd de k3s ----
# k3s no ve las imágenes de docker directamente. Save+import las mete al ctr namespace.
for api in "${APIS[@]}"; do
  img="cafeboreal/${api}:${TAG}"
  echo "[20] Import $img → k3s containerd ..."
  docker save "$img" | sudo k3s ctr images import -
done

# ---- 3) Apply manifests ----
echo "[20] Aplicando ConfigMap y Deployments/Services..."
kubectl apply -f "$K8S_DIR/20-apis-configmap.yaml"
kubectl apply -f "$K8S_DIR/21-catalog-api.yaml"
kubectl apply -f "$K8S_DIR/22-customers-api.yaml"
kubectl apply -f "$K8S_DIR/23-orders-api.yaml"

echo "[20] Aplicando Ingress..."
kubectl apply -f "$K8S_DIR/24-ingress.yaml"

# ---- 4) Esperar Ready ----
for api in "${APIS[@]}"; do
  echo "[20] Esperando $api Available..."
  kubectl -n cafeboreal rollout status deploy/$api --timeout=120s
done

echo "[20] Estado final:"
kubectl -n cafeboreal get pod,svc,ingress -o wide
