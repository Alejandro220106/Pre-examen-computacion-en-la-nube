#!/usr/bin/env bash
# 60-deploy-frontend.sh — Copia el Panel Admin a /var/www/cafeboreal y recarga nginx.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Ejecutar con sudo: sudo bash $0" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SRC="$REPO_ROOT/source/frontend"

echo "[60] Desplegando frontend a /var/www/cafeboreal..."
mkdir -p /var/www/cafeboreal
# Reemplaza la landing minimal por el panel completo
cp "$SRC"/index.html    /var/www/cafeboreal/
cp "$SRC"/style.css     /var/www/cafeboreal/
cp "$SRC"/app.js        /var/www/cafeboreal/
cp "$SRC"/manifest.json /var/www/cafeboreal/
cp "$SRC"/sw.js         /var/www/cafeboreal/
chown -R www-data:www-data /var/www/cafeboreal
chmod -R 644 /var/www/cafeboreal/*
find /var/www/cafeboreal -type d -exec chmod 755 {} \;

nginx -t
systemctl reload nginx

echo "[60] OK — https://localhost/  ya sirve el Panel Admin."
