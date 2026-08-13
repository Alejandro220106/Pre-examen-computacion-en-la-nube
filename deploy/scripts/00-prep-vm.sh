#!/usr/bin/env bash
# 00-prep-vm.sh — Preparación base de la VM Ubuntu 22.04 / Debian 12.
# Idempotente: se puede correr varias veces sin romper nada.
# Requiere: sudo.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Ejecutar con sudo: sudo bash $0" >&2
  exit 1
fi

echo "[00] Actualizando índices de paquetes..."
apt-get update -qq

echo "[00] Instalando utilidades base..."
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  curl wget git jq ca-certificates gnupg lsb-release \
  ufw openssl apache2-utils net-tools unzip \
  software-properties-common apt-transport-https

echo "[00] Configurando UFW (solo 22/80/443)..."
ufw --force reset >/dev/null
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp   comment 'ssh'
ufw allow 80/tcp   comment 'http-redirect'
ufw allow 443/tcp  comment 'https'
ufw --force enable
ufw status verbose

echo "[00] Endureciendo SSH (deshabilitar login root)..."
if grep -qE '^\s*PermitRootLogin' /etc/ssh/sshd_config; then
  sed -i 's/^\s*PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config
else
  echo 'PermitRootLogin no' >> /etc/ssh/sshd_config
fi
systemctl reload ssh || systemctl reload sshd || true

echo "[00] OK."
