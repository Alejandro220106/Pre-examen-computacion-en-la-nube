#!/usr/bin/env bash
# 02-tls-certs.sh — Genera CA local + certificado autofirmado para localhost.
# Idempotente: si ya existen, no los sobreescribe (usar --force para regenerar).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CERT_DIR="$REPO_ROOT/deploy/nginx/certs"
FORCE="${1:-}"

mkdir -p "$CERT_DIR"
cd "$CERT_DIR"

if [[ -f server.crt && "$FORCE" != "--force" ]]; then
  echo "[02] Certs ya existen en $CERT_DIR (usar --force para regenerar)."
  openssl x509 -in server.crt -noout -subject -issuer -dates
  exit 0
fi

echo "[02] Generando CA local Cafe-Boreal-CA..."
openssl genrsa -out ca.key 4096 2>/dev/null
openssl req -x509 -new -nodes -key ca.key -sha256 -days 730 \
  -subj "/C=CR/ST=SJ/L=SanJose/O=Cafe Boreal SRL/OU=ITI-522/CN=Cafe-Boreal-CA" \
  -out ca.crt 2>/dev/null

echo "[02] Generando cert de servidor para localhost..."
openssl genrsa -out server.key 2048 2>/dev/null
openssl req -new -key server.key \
  -subj "/C=CR/ST=SJ/L=SanJose/O=Cafe Boreal SRL/OU=ITI-522/CN=localhost" \
  -out server.csr 2>/dev/null

cat > server.ext <<'EOF'
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage=digitalSignature, keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=@alt_names
[alt_names]
DNS.1=localhost
DNS.2=cafeboreal.local
IP.1=127.0.0.1
IP.2=::1
EOF

openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial \
  -out server.crt -days 365 -sha256 -extfile server.ext 2>/dev/null

rm -f server.csr server.ext ca.srl
chmod 600 ca.key server.key
chmod 644 ca.crt server.crt

echo "[02] Cert emitido:"
openssl x509 -in server.crt -noout -subject -issuer -dates
echo "[02] OK. Ubicación: $CERT_DIR"
