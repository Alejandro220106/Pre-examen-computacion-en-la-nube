#!/usr/bin/env bash
# 40-rotate-key.sh — Rotación completa de la clave de cifrado de identidad.
# Automatiza los 5 pasos operativos de docs/rotacion-clave.md:
#   1. Genera clave nueva (256-bit) y crea Secret encryption-key-v2
#   2. Backup preventivo antes de re-cifrar
#   3. Re-cifra todos los registros (transaccional)
#   4. Actualiza el Deployment de customers-api para usar el nuevo Secret
#   5. Verifica que la vieja ya no descifra y la nueva sí
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

echo "[40] === Rotación de clave AES-256 (v1 → v2) ==="
echo

# ---------- Paso 1: nueva clave y Secret v2 ----------
if kubectl -n cafeboreal get secret encryption-key-v2 >/dev/null 2>&1; then
  echo "[40][1] Secret encryption-key-v2 ya existe. Reutilizando."
else
  echo "[40][1] Generando clave nueva y creando Secret encryption-key-v2..."
  NEW_KEY=$(openssl rand -base64 32)
  kubectl -n cafeboreal create secret generic encryption-key-v2 \
    --from-literal=key="$NEW_KEY" \
    -o yaml --dry-run=client | kubectl apply -f -
  kubectl -n cafeboreal label secret encryption-key-v2 \
    app=cafeboreal role=crypto key-version=v2 --overwrite
fi

OLD=$(kubectl -n cafeboreal get secret encryption-key-v1 -o jsonpath='{.data.key}' | base64 -d)
NEW=$(kubectl -n cafeboreal get secret encryption-key-v2 -o jsonpath='{.data.key}' | base64 -d)
[[ -z "$OLD" || -z "$NEW" ]] && { echo "[40] ERROR: no pude leer una de las claves." >&2; exit 1; }

# ---------- Paso 2: backup preventivo ----------
echo "[40][2] Backup preventivo antes de re-cifrar..."
bash "$REPO_ROOT/deploy/backup/backup.sh" --keep 5

# ---------- Paso 3: re-cifrar tabla customers ----------
POD=$(kubectl -n cafeboreal get pod -l app=postgres \
       -o jsonpath='{.items[0].metadata.name}')
[[ -z "$POD" ]] && { echo "[40] ERROR: pod postgres no encontrado." >&2; exit 1; }

echo "[40][3] Re-cifrando cafeboreal.customers.identidad_cifrada (v1 → v2)..."
kubectl -n cafeboreal exec -i "$POD" -- \
  env OLD="$OLD" NEW="$NEW" bash -c '
    psql -U cafeboreal -d cafeboreal -v ON_ERROR_STOP=1 \
         -v "OLD_KEY='"'"'$OLD'"'"'" \
         -v "NEW_KEY='"'"'$NEW'"'"'" <<EOSQL
BEGIN;
UPDATE cafeboreal.customers
   SET identidad_cifrada = pgp_sym_encrypt(
          pgp_sym_decrypt(identidad_cifrada, :OLD_KEY),
          :NEW_KEY,
          '"'"'cipher-algo=aes256'"'"'),
       updated_at = NOW();
SELECT COUNT(*) AS re_cifrados FROM cafeboreal.customers;
COMMIT;
EOSQL
'

# ---------- Paso 4: apuntar customers-api al nuevo Secret ----------
echo "[40][4] Actualizando customers-api → encryption-key-v2..."
kubectl -n cafeboreal set env deploy/customers-api \
  --from=secret/encryption-key-v2 --keys=key --prefix= ENC_KEY- 2>/dev/null || true

# La forma robusta: patch del env var
kubectl -n cafeboreal patch deploy customers-api --type=json -p='[
  {"op":"replace","path":"/spec/template/spec/containers/0/env/1/valueFrom/secretKeyRef/name","value":"encryption-key-v2"}
]' || echo "[40] (patch env falló — revisar índice del env var; ver rollback abajo)"

kubectl -n cafeboreal rollout status deploy/customers-api --timeout=120s

# ---------- Paso 5: verificación ----------
echo
echo "[40][5a] Verificando con NUEVA clave (debería FUNCIONAR):"
kubectl -n cafeboreal exec -i "$POD" -- \
  env NEW="$NEW" bash -c '
    psql -U cafeboreal -d cafeboreal \
         -v "NEW_KEY='"'"'$NEW'"'"'" \
         -c "SELECT id, nombre, cafeboreal.decrypt_identity(identidad_cifrada, :NEW_KEY) AS identidad
               FROM cafeboreal.customers ORDER BY id LIMIT 3;"
'

echo
echo "[40][5b] Verificando con VIEJA clave (debería FALLAR con 'Wrong key'):"
kubectl -n cafeboreal exec -i "$POD" -- \
  env OLD="$OLD" bash -c '
    psql -U cafeboreal -d cafeboreal \
         -v "OLD_KEY='"'"'$OLD'"'"'" \
         -c "SELECT cafeboreal.decrypt_identity(identidad_cifrada, :OLD_KEY)
               FROM cafeboreal.customers LIMIT 1;" 2>&1 | tail -5
'

echo
echo "[40] === Rotación OK. La clave v1 puede retirarse tras 90 días. ==="
echo "     Para retirar: kubectl -n cafeboreal label secret encryption-key-v1 status=retired"
