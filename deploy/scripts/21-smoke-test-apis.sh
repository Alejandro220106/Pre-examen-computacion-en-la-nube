#!/usr/bin/env bash
# 21-smoke-test-apis.sh — Verifica que las 3 APIs responden por Ingress y por
# el Nginx del host con HTTPS. Comprueba también que la identidad se sirve EN
# CLARO por API pero se guarda CIFRADA en BD.
set -uo pipefail

pass=0; fail=0
check() {
  local name="$1"; shift
  local out
  if out=$("$@" 2>&1); then
    printf "  [OK]   %s\n" "$name"; pass=$((pass+1))
  else
    printf "  [FAIL] %s\n%s\n" "$name" "$out"; fail=$((fail+1))
  fi
}

BASE_INT="http://127.0.0.1:8080"
BASE_EXT="https://localhost"

echo "=== Smoke test APIs (Sección 3) ==="

echo "-- Healthz por Ingress interno --"
check "catalog /healthz"    bash -c "curl -sf $BASE_INT/api/catalog/healthz -H 'Host: localhost'   | grep -q '\"status\":\"ok\"'"
check "customers /healthz"  bash -c "curl -sf $BASE_INT/api/customers/healthz -H 'Host: localhost' | grep -q '\"status\":\"ok\"'"
check "orders /healthz"     bash -c "curl -sf $BASE_INT/api/orders/healthz -H 'Host: localhost'    | grep -q '\"status\":\"ok\"'"

echo "-- Healthz por Nginx frontal (HTTPS del host) --"
check "catalog /healthz HTTPS"   bash -c "curl -skf $BASE_EXT/api/catalog/healthz   | grep -q '\"status\":\"ok\"'"
check "customers /healthz HTTPS" bash -c "curl -skf $BASE_EXT/api/customers/healthz | grep -q '\"status\":\"ok\"'"
check "orders /healthz HTTPS"    bash -c "curl -skf $BASE_EXT/api/orders/healthz    | grep -q '\"status\":\"ok\"'"

echo "-- Listas de datos (esperan ≥50 productos / ≥10 clientes por el seed) --"
check "catalog >= 50" bash -c "curl -sk $BASE_EXT/api/catalog?limit=200 | grep -o '\"id\":' | wc -l | awk '\$1>=50{exit 0}\$1<50{exit 1}'"
check "customers >= 10" bash -c "curl -sk $BASE_EXT/api/customers?limit=200 | grep -o '\"id\":' | wc -l | awk '\$1>=10{exit 0}\$1<10{exit 1}'"

echo "-- CRUD end-to-end --"
NEW_SKU="CB-TEST-$$"
CREATED=$(curl -sk -X POST $BASE_EXT/api/catalog -H 'Content-Type: application/json' \
  -d "{\"sku\":\"$NEW_SKU\",\"nombre\":\"Test product\",\"precio\":1000,\"stock\":5}")
check "POST catalog crea producto" bash -c "echo '$CREATED' | grep -q '\"sku\":\"$NEW_SKU\"'"
NEW_ID=$(echo "$CREATED" | grep -oE '"id":[0-9]+' | head -1 | cut -d: -f2)

check "GET producto recién creado" bash -c "curl -sk $BASE_EXT/api/catalog/$NEW_ID | grep -q '\"sku\":\"$NEW_SKU\"'"
check "DELETE producto (soft)" bash -c "curl -sk -o /dev/null -w '%{http_code}' -X DELETE $BASE_EXT/api/catalog/$NEW_ID | grep -q 204"

echo "-- Cifrado de identidad: API vs SELECT directo --"
# API responde con identidad EN CLARO
API_IDENT=$(curl -sk $BASE_EXT/api/customers/1 | grep -oE '"identidad":"[^"]+"' | head -1)
check "API sirve identidad EN CLARO (no vacía)" bash -c "[[ -n '$API_IDENT' && '$API_IDENT' != '\"identidad\":\"\"' ]]"

# SELECT directo muestra bytea
POD=$(kubectl -n cafeboreal get pod -l app=postgres -o jsonpath='{.items[0].metadata.name}')
DB_RAW=$(kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -tA -c \
  "SELECT encode(identidad_cifrada,'base64') FROM cafeboreal.customers WHERE id=1;" 2>/dev/null)
check "BD guarda identidad CIFRADA (bytea b64 no es texto plano)" bash -c "[[ -n '$DB_RAW' && \${#DB_RAW} -gt 40 ]]"

echo
echo "-- Muestras (para copiar a evidence/) --"
echo "  API (cliente 1, identidad EN CLARO):"
curl -sk $BASE_EXT/api/customers/1 | head -c 500; echo
echo "  BD (cliente 1, identidad CIFRADA en base64):"
echo "  $DB_RAW"

echo
echo "=== Resultado: $pass OK / $fail FAIL ==="
[[ $fail -eq 0 ]] && exit 0 || exit 1
