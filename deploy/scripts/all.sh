#!/usr/bin/env bash
# all.sh — Orquestador master. Corre TODO el stack de cero en la VM.
# Estimado: 15-25 min con red decente.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Este orquestador requiere sudo (invoca scripts que sí lo requieren)." >&2
  echo "Uso: sudo bash $0" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO_ROOT"

log() { printf "\n\033[1;36m[all] %s\033[0m\n" "$*"; }

log "0/12  prep VM (UFW, ssh, paquetes)";                bash deploy/scripts/00-prep-vm.sh
log "1/12  install Docker + k3s";                        bash deploy/scripts/01-install-docker-k3s.sh
log "2/12  TLS certs";                                    bash deploy/scripts/02-tls-certs.sh
log "3/12  Nginx frontal + landing";                     bash deploy/scripts/03-nginx.sh
log "4/12  Postgres en K8s";                              sudo -u "${SUDO_USER:-$USER}" bash deploy/scripts/04-postgres.sh
log "5/12  Smoke test infra";                             sudo -u "${SUDO_USER:-$USER}" bash deploy/scripts/99-smoke-test.sh || true
log "6/12  ingress-nginx en k3s";                         bash deploy/scripts/05-install-ingress-nginx.sh
log "7/12  Seed BD + Secret cifrado";                     sudo -u "${SUDO_USER:-$USER}" bash deploy/scripts/10-seed.sh
log "8/12  Build + deploy 3 APIs";                        sudo -u "${SUDO_USER:-$USER}" bash deploy/scripts/20-deploy-apis.sh
log "9/12  Legacy LAMP + /legacy/inventory";              bash deploy/scripts/30-install-legacy.sh
log "10/12 Observabilidad (Prometheus+Loki+Grafana)";    sudo -u "${SUDO_USER:-$USER}" bash deploy/scripts/50-install-monitoring.sh
log "11/12 Frontend Panel Admin";                         bash deploy/scripts/60-deploy-frontend.sh
log "12/12 Smoke test APIs";                              sudo -u "${SUDO_USER:-$USER}" bash deploy/scripts/21-smoke-test-apis.sh || true

log "DONE — visitá https://localhost/ (Panel Admin), http://<vm>:30555 (Grafana)"
