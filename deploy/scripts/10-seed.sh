#!/usr/bin/env bash
# 10-seed.sh — Aplica el Secret de la clave AES-256, corre schema y seed en
# Postgres, y verifica que la identidad quedó cifrada en BD y descifrable con
# la clave. Requiere: k3s corriendo, postgres pod Ready, kubectl accesible.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
K8S_DIR="$REPO_ROOT/deploy/k8s"
SEED_DIR="$REPO_ROOT/deploy/seed"

echo "[10] Aplicando Secret encryption-key-v1..."
kubectl apply -f "$K8S_DIR/10-encryption-key-secret.yaml"

echo "[10] Leyendo clave desde el Secret..."
ENC_KEY=$(kubectl -n cafeboreal get secret encryption-key-v1 \
           -o jsonpath='{.data.key}' | base64 -d)
[[ -z "$ENC_KEY" ]] && { echo "[10] ERROR: clave vacía." >&2; exit 1; }

POD=$(kubectl -n cafeboreal get pod -l app=postgres \
       -o jsonpath='{.items[0].metadata.name}')
[[ -z "$POD" ]] && { echo "[10] ERROR: pod postgres no encontrado." >&2; exit 1; }

# Ejecuta psql dentro del pod, pasando la clave por env y montándola como
# variable psql :ENC_KEY con comillas simples incluidas ('clave').
# Esto es lo que espera 01-seed.sql en pgp_sym_encrypt(..., :ENC_KEY).
run_psql() {
  local sql_file="$1"
  kubectl -n cafeboreal exec -i "$POD" -- \
    env PGPASSWORD_KEY="$ENC_KEY" \
    bash -c "psql -U cafeboreal -d cafeboreal -v ON_ERROR_STOP=1 \
             -v \"ENC_KEY='\$PGPASSWORD_KEY'\"" < "$sql_file"
}

echo "[10] Aplicando schema..."
run_psql "$SEED_DIR/00-schema.sql" | tail -30

echo "[10] Aplicando seed (clave inyectada como psql var — no queda en el .sql)..."
run_psql "$SEED_DIR/01-seed.sql"

echo ""
echo "[10] === EVIDENCIA 1: SELECT DIRECTO — identidad CIFRADA en BD ==="
kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -x -c \
  "SELECT id, nombre, encode(identidad_cifrada,'base64') AS identidad_bytea_b64
     FROM cafeboreal.customers ORDER BY id LIMIT 2;"

echo ""
echo "[10] === EVIDENCIA 2: mismo cliente DESCIFRADO con la clave ==="
kubectl -n cafeboreal exec -i "$POD" -- \
  env PGPASSWORD_KEY="$ENC_KEY" \
  bash -c 'psql -U cafeboreal -d cafeboreal -x \
    -v "ENC_KEY='"'"'$PGPASSWORD_KEY'"'"'" \
    -c "SELECT id, nombre, cafeboreal.decrypt_identity(identidad_cifrada, :ENC_KEY) AS identidad
          FROM cafeboreal.customers ORDER BY id LIMIT 2;"'

echo "[10] OK — seed completo, identidad cifrada verificada."
