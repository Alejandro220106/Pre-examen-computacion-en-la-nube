#!/usr/bin/env bash
# backup.sh — Dump comprimido de la BD cafeboreal desde el pod de Postgres.
# Salida: deploy/backup/dumps/cafeboreal_<timestamp>.sql.gz
# Uso: bash deploy/backup/backup.sh [--keep N]  (default keep=5)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DUMP_DIR="$REPO_ROOT/deploy/backup/dumps"
KEEP=5
if [[ "${1:-}" == "--keep" && -n "${2:-}" ]]; then KEEP="$2"; fi

mkdir -p "$DUMP_DIR"
TS=$(date +%Y%m%d-%H%M%S)
OUT="$DUMP_DIR/cafeboreal_$TS.sql.gz"

POD=$(kubectl -n cafeboreal get pod -l app=postgres \
       -o jsonpath='{.items[0].metadata.name}')
[[ -z "$POD" ]] && { echo "[bk] ERROR: pod postgres no encontrado." >&2; exit 1; }

echo "[bk] Generando dump en el pod y streaming a $OUT ..."
# --clean --if-exists: el restore borra objetos antes de recrear (idempotente).
# --no-owner --no-acl: portable entre entornos.
# Comprime en el host (mejor uso de CPU host vs pod).
kubectl -n cafeboreal exec "$POD" -- \
  pg_dump -U cafeboreal -d cafeboreal \
          --clean --if-exists --no-owner --no-acl \
          --format=plain \
  | gzip -9 > "$OUT"

SIZE=$(du -h "$OUT" | cut -f1)
echo "[bk] Dump listo: $OUT ($SIZE)"

# Verificar integridad del gzip
gzip -t "$OUT" && echo "[bk] gzip -t OK"

# Rotación: dejar solo los últimos $KEEP
echo "[bk] Rotando (keep=$KEEP)..."
ls -1t "$DUMP_DIR"/cafeboreal_*.sql.gz 2>/dev/null | tail -n +$((KEEP+1)) | xargs -r rm -v

echo "[bk] Dumps actuales:"
ls -lh "$DUMP_DIR"/cafeboreal_*.sql.gz 2>/dev/null || echo "(ninguno)"
