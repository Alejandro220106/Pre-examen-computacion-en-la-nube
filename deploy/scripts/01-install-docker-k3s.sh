#!/usr/bin/env bash
# 01-install-docker-k3s.sh — Instala Docker Engine + k3s.
# k3s se instala con Traefik deshabilitado (Nginx del host termina TLS).
# Idempotente.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Ejecutar con sudo: sudo bash $0" >&2
  exit 1
fi

REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"

# --- Docker Engine ---
if ! command -v docker >/dev/null 2>&1; then
  echo "[01] Instalando Docker Engine..."
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
    gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  systemctl enable --now docker
else
  echo "[01] Docker ya instalado, saltando."
fi

# Añadir usuario al grupo docker (una sola vez)
if ! groups "$REAL_USER" | grep -q '\bdocker\b'; then
  usermod -aG docker "$REAL_USER"
  echo "[01] Usuario $REAL_USER añadido a grupo 'docker' (requiere re-login para tomar efecto)."
fi

# --- k3s ---
if ! command -v k3s >/dev/null 2>&1; then
  echo "[01] Instalando k3s (sin Traefik)..."
  # --disable traefik: usamos Nginx del host + ingress-nginx interno
  # --write-kubeconfig-mode 644: para que el usuario no-root pueda leer
  curl -sfL https://get.k3s.io | \
    INSTALL_K3S_EXEC="--disable=traefik --write-kubeconfig-mode=644" sh -
else
  echo "[01] k3s ya instalado, saltando reinstalación."
fi

# --- kubeconfig accesible ---
mkdir -p "$REAL_HOME/.kube"
cp /etc/rancher/k3s/k3s.yaml "$REAL_HOME/.kube/config"
chown -R "$REAL_USER:$REAL_USER" "$REAL_HOME/.kube"
chmod 600 "$REAL_HOME/.kube/config"

# kubectl alias del binario k3s (si no existe kubectl standalone)
if ! command -v kubectl >/dev/null 2>&1; then
  ln -sf /usr/local/bin/k3s /usr/local/bin/kubectl
fi

echo "[01] Esperando que el nodo esté Ready..."
for i in {1..30}; do
  if sudo -u "$REAL_USER" kubectl get nodes 2>/dev/null | grep -q ' Ready '; then
    echo "[01] Nodo Ready."
    break
  fi
  sleep 2
done

sudo -u "$REAL_USER" kubectl get nodes -o wide
echo "[01] OK."
