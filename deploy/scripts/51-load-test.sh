#!/usr/bin/env bash
# 51-load-test.sh — Dos perfiles de prueba de carga con Apache Bench (ab).
# Perfil 1 (baja):  100 req concurrencia 5 sobre /api/catalog
# Perfil 2 (alta): 2000 req concurrencia 50 mezclando /catalog y /customers
# Guarda reportes en evidence/seccion-5/
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$REPO_ROOT/evidence/seccion-5"
mkdir -p "$OUT"

BASE="${BASE:-https://localhost}"

command -v ab >/dev/null || {
  echo "[lt] instalar apache2-utils: sudo apt-get install -y apache2-utils" >&2
  exit 1
}

run_ab() {
  local label="$1" req="$2" con="$3" url="$4" out_file="$5"
  echo "[lt] === $label ($req req, c=$con) → $url ==="
  ab -q -k -n "$req" -c "$con" -s 30 "$url" | tee "$out_file"
  echo
}

echo "[lt] Sanity: healthz debe responder ok"
curl -sk "$BASE/api/catalog/healthz"   | head -c 200 && echo
curl -sk "$BASE/api/customers/healthz" | head -c 200 && echo
curl -sk "$BASE/api/orders/healthz"    | head -c 200 && echo

# ---- Perfil 1: baja ----
run_ab "PERFIL 1 (baja)" 100 5 \
  "$BASE/api/catalog?limit=50" \
  "$OUT/loadtest-p1-catalog.txt"

# ---- Perfil 2: alta ----
# ab no soporta mezcla nativamente; hacemos dos ráfagas en paralelo
echo "[lt] === PERFIL 2 (alta, mixto en paralelo) ==="
(
  run_ab "  P2/catalog"   1000 25 "$BASE/api/catalog?limit=50"   "$OUT/loadtest-p2-catalog.txt"
) &
PID1=$!
(
  run_ab "  P2/customers" 1000 25 "$BASE/api/customers?limit=50" "$OUT/loadtest-p2-customers.txt"
) &
PID2=$!
wait $PID1 $PID2

echo "[lt] Reportes en $OUT"

# Extraer p95 y errores de cada reporte
echo
echo "[lt] === Resumen ==="
for f in "$OUT"/loadtest-*.txt; do
  echo "--- $(basename "$f") ---"
  grep -E "^(Complete|Failed|Requests per second|Time per request|Percentage of the requests|  95%)" "$f" | head -20
  echo
done
