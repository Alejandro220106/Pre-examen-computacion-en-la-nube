#!/usr/bin/env bash
# 04-postgres.sh — Despliega PostgreSQL 16 en k3s con PVC.
# Namespace: cafeboreal. Corre como usuario normal (usa kubectl del user).
# Idempotente: kubectl apply.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
K8S_DIR="$REPO_ROOT/deploy/k8s"

if ! command -v kubectl >/dev/null 2>&1; then
  echo "[04] ERROR: kubectl no encontrado. Correr 01-install-docker-k3s.sh." >&2
  exit 1
fi

echo "[04] Aplicando manifests base..."
kubectl apply -f "$K8S_DIR/00-namespace.yaml"
kubectl apply -f "$K8S_DIR/01-postgres-secret.yaml"
kubectl apply -f "$K8S_DIR/02-postgres-pvc.yaml"
kubectl apply -f "$K8S_DIR/03-postgres-deploy.yaml"
kubectl apply -f "$K8S_DIR/04-postgres-svc.yaml"

echo "[04] Esperando que el pod de Postgres esté Ready (hasta 3 min)..."
kubectl -n cafeboreal wait --for=condition=Ready pod \
  -l app=postgres --timeout=180s

echo "[04] Estado:"
kubectl -n cafeboreal get pod,pvc,svc -o wide

echo "[04] Probando conexión con psql interno..."
POD=$(kubectl -n cafeboreal get pod -l app=postgres -o jsonpath='{.items[0].metadata.name}')
kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -c "SELECT version();" | head -3

echo "[04] Habilitando extensión pgcrypto (necesaria para v2/v4)..."
kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -c "CREATE EXTENSION IF NOT EXISTS pgcrypto;"

echo "[04] OK."
