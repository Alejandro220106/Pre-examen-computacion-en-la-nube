#!/usr/bin/env bash
# 03-nginx.sh — Instala Nginx en el host, copia nginx.conf y certs, arranca servicio.
# Idempotente.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Ejecutar con sudo: sudo bash $0" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CERT_DIR="$REPO_ROOT/deploy/nginx/certs"
CONF_SRC="$REPO_ROOT/deploy/nginx/nginx.conf"

if [[ ! -f "$CERT_DIR/server.crt" || ! -f "$CERT_DIR/server.key" ]]; then
  echo "[03] ERROR: no hay certs en $CERT_DIR. Correr 02-tls-certs.sh primero." >&2
  exit 1
fi

if ! command -v nginx >/dev/null 2>&1; then
  echo "[03] Instalando nginx..."
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx
fi

echo "[03] Copiando certs a /etc/nginx/certs/..."
mkdir -p /etc/nginx/certs
cp "$CERT_DIR/server.crt" /etc/nginx/certs/server.crt
cp "$CERT_DIR/server.key" /etc/nginx/certs/server.key
chmod 600 /etc/nginx/certs/server.key
chmod 644 /etc/nginx/certs/server.crt

echo "[03] Copiando nginx.conf..."
cp "$CONF_SRC" /etc/nginx/nginx.conf

# Landing page mínima con la frase antifraude visible
mkdir -p /var/www/cafeboreal
cat > /var/www/cafeboreal/index.html <<'HTML'
<!doctype html>
<html lang="es">
<head><meta charset="utf-8"><title>Café Boreal — Sección 1</title>
<style>body{font-family:system-ui;padding:2rem;max-width:640px;margin:auto}
code{background:#eee;padding:.2rem .4rem;border-radius:.2rem}</style></head>
<body>
<h1>Café Boreal S.R.L.</h1>
<p>Infraestructura base operativa (v1-Infraestructura).</p>
<p><strong>Frase antifraude:</strong> <code>Café Boreal ITI-522 — Arce & Solis — 13/08/2026</code></p>
<ul>
  <li><a href="/api/catalog/healthz">/api/catalog/healthz</a> (pendiente v3)</li>
  <li><a href="/legacy/inventory">/legacy/inventory</a> (pendiente v4)</li>
</ul>
</body></html>
HTML

echo "[03] Validando configuración..."
nginx -t

echo "[03] Reiniciando nginx..."
systemctl enable --now nginx
systemctl reload nginx

echo "[03] OK. Probando HTTPS..."
curl -kIs https://localhost/ | head -5 || true
echo "[03] Probando redirect HTTP..."
curl -Is http://localhost/ | head -3 || true
