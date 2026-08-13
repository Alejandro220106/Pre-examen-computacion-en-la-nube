#!/usr/bin/env bash
# 30-install-legacy.sh — Instala LAMP nativo (Apache + PHP + MariaDB) y
# despliega el endpoint /legacy/inventory. Equivalente funcional a XAMPP en
# Ubuntu Server. Idempotente.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Ejecutar con sudo: sudo bash $0" >&2
  exit 1
fi

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
LEGACY_SRC="$REPO_ROOT/source/legacy-inventory"

echo "[30] Instalando Apache, PHP y MariaDB..."
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  apache2 \
  php php-cli php-mysql php-mbstring php-xml libapache2-mod-php \
  mariadb-server mariadb-client

echo "[30] Configurando MariaDB (bind 127.0.0.1)..."
sed -i 's/^bind-address.*/bind-address = 127.0.0.1/' /etc/mysql/mariadb.conf.d/50-server.cnf || true
systemctl enable --now mariadb

echo "[30] Aplicando schema + seed en MariaDB..."
mysql -uroot < "$LEGACY_SRC/schema.sql"
mysql -uroot cafeboreal_legacy < "$LEGACY_SRC/seed.sql"

echo "[30] Desplegando código PHP en /var/www/legacy..."
mkdir -p /var/www/legacy
cp "$LEGACY_SRC/index.php" /var/www/legacy/index.php
chown -R www-data:www-data /var/www/legacy
chmod 644 /var/www/legacy/index.php

echo "[30] Configurando vhost Apache en :8081..."
# El puerto default 80 de Apache lo desactivamos para no chocar con Nginx del host
if grep -q "^Listen 80" /etc/apache2/ports.conf; then
  sed -i 's/^Listen 80/#Listen 80/' /etc/apache2/ports.conf
fi
if grep -q "^Listen 443" /etc/apache2/ports.conf; then
  sed -i 's/^Listen 443/#Listen 443/' /etc/apache2/ports.conf
fi

cp "$LEGACY_SRC/apache-vhost.conf" /etc/apache2/sites-available/cafeboreal-legacy.conf

# Deshabilitar sitios default para evitar conflictos
a2dissite 000-default.conf default-ssl.conf 2>/dev/null || true
a2ensite cafeboreal-legacy.conf
a2enmod headers rewrite

apache2ctl configtest
systemctl enable --now apache2
systemctl reload apache2

echo "[30] Probando endpoint..."
sleep 1
curl -sf http://127.0.0.1:8081/legacy/healthz | head -c 300 && echo
curl -sf "http://127.0.0.1:8081/legacy/inventory?sku=CB-CAF-001" | head -c 300 && echo

echo "[30] OK — legacy up en http://127.0.0.1:8081/legacy/*"
