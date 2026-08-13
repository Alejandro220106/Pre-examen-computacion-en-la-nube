#!/usr/bin/env bash
# restore.sh — Restaura el dump más reciente (o uno específico) en la BD.
# Uso:
#   bash deploy/backup/restore.sh                            # último dump
#   bash deploy/backup/restore.sh <ruta-al-.sql.gz>          # dump específico
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DUMP_DIR="$REPO_ROOT/deploy/backup/dumps"

if [[ -n "${1:-}" ]]; then
  DUMP="$1"
else
  DUMP=$(ls -1t "$DUMP_DIR"/cafeboreal_*.sql.gz 2>/dev/null | head -1 || true)
fi
[[ -z "$DUMP" || ! -f "$DUMP" ]] && { echo "[rs] ERROR: no hay dump para restaurar." >&2; exit 1; }

POD=$(kubectl -n cafeboreal get pod -l app=postgres \
       -o jsonpath='{.items[0].metadata.name}')
[[ -z "$POD" ]] && { echo "[rs] ERROR: pod postgres no encontrado." >&2; exit 1; }

echo "[rs] Restaurando desde: $DUMP"
echo "[rs] Pod destino: $POD"
echo "[rs] Conteos ANTES del restore:"
kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -c \
  "SELECT 'catalog' AS t, COUNT(*) FROM cafeboreal.catalog
   UNION ALL SELECT 'customers', COUNT(*) FROM cafeboreal.customers
   UNION ALL SELECT 'orders', COUNT(*) FROM cafeboreal.orders;" \
  2>/dev/null || echo "(schema todavía no existe — restore lo creará)"

echo "[rs] Aplicando dump (streaming)..."
gunzip -c "$DUMP" | \
  kubectl -n cafeboreal exec -i "$POD" -- \
    psql -U cafeboreal -d cafeboreal -v ON_ERROR_STOP=1 -q

echo "[rs] Conteos DESPUÉS del restore:"
kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -c \
  "SELECT 'catalog' AS t, COUNT(*) FROM cafeboreal.catalog
   UNION ALL SELECT 'customers', COUNT(*) FROM cafeboreal.customers
   UNION ALL SELECT 'orders', COUNT(*) FROM cafeboreal.orders
   UNION ALL SELECT 'order_items', COUNT(*) FROM cafeboreal.order_items;"

echo "[rs] Verificando cifrado post-restore (primer cliente):"
kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -c \
  "SELECT id, nombre, octet_length(identidad_cifrada) AS bytes_cifrados
     FROM cafeboreal.customers ORDER BY id LIMIT 1;"

echo "[rs] OK — restore completo."
