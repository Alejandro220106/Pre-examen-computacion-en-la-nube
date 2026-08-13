#!/usr/bin/env bash
# 50-install-monitoring.sh — Prometheus + Loki + Promtail + Grafana.
# Grafana queda expuesto en NodePort 30555 → accesible en http://<vm>:30555
# El examen pide "Grafana en :5555" — el Nginx del host puede reverse-proxear.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
K8S_DIR="$REPO_ROOT/deploy/k8s"

echo "[50] Aplicando namespace monitoring..."
kubectl apply -f "$K8S_DIR/30-monitoring-namespace.yaml"

echo "[50] Aplicando Prometheus..."
kubectl apply -f "$K8S_DIR/31-prometheus.yaml"

echo "[50] Aplicando Loki..."
kubectl apply -f "$K8S_DIR/32-loki.yaml"

echo "[50] Aplicando Promtail (DaemonSet)..."
kubectl apply -f "$K8S_DIR/33-promtail.yaml"

echo "[50] Aplicando Grafana..."
kubectl apply -f "$K8S_DIR/34-grafana.yaml"

echo "[50] Esperando pods Ready..."
kubectl -n monitoring rollout status deploy/prometheus --timeout=120s
kubectl -n monitoring rollout status deploy/loki       --timeout=120s
kubectl -n monitoring rollout status deploy/grafana    --timeout=120s
kubectl -n monitoring rollout status ds/promtail       --timeout=120s

echo "[50] Estado:"
kubectl -n monitoring get pod,svc

echo
echo "[50] Grafana: http://<host>:30555 (admin / cafeboreal2026, anon Viewer habilitado)"
echo "[50] Datasources Prometheus + Loki auto-provisionados; dashboard 'Café Boreal — Overview' cargado."
echo "[50] OK."
