# Procedimiento de Rotación de Clave de Cifrado

**Aplica a:** clave AES-256 usada por `pgp_sym_encrypt` sobre `customers.identidad_cifrada`.
**Objetivo:** rotar la clave sin downtime perceptible ni pérdida de datos, dejando evidencia del cambio.

---

## Principios

1. **Nunca borrar la clave vieja antes de re-cifrar todos los datos con la nueva.**
2. **Dos claves coexisten durante la ventana de rotación** (`v1` y `v2`). La API sabe usar ambas.
3. **La rotación es una operación auditable** — deja registro en `docs/bitacora.md` y en `docs/rotacion-clave.md` (esta sección "Registro").
4. **Al finalizar, la clave vieja se marca como "retirada" pero NO se destruye por 90 días** por si aparece un dump viejo que haya que restaurar.

---

## Procedimiento paso a paso (simulado en el examen)

### Paso 1 — Generar la nueva clave

En Windows PowerShell:
```powershell
$bytes = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
[Convert]::ToBase64String($bytes)
```

O en Linux:
```bash
openssl rand -base64 32
```

### Paso 2 — Crear el Secret `encryption-key-v2`

```bash
kubectl -n cafeboreal create secret generic encryption-key-v2 \
  --from-literal=key='<clave-nueva-base64>' \
  --dry-run=client -o yaml \
  | tee deploy/k8s/11-encryption-key-v2-secret.yaml \
  | kubectl apply -f -

# Etiquetar como "activa"
kubectl -n cafeboreal label secret encryption-key-v2 key-version=v2 role=crypto app=cafeboreal
```

### Paso 3 — Re-cifrar la tabla

Con ambas claves cargadas en variables psql:

```bash
OLD=$(kubectl -n cafeboreal get secret encryption-key-v1 -o jsonpath='{.data.key}' | base64 -d)
NEW=$(kubectl -n cafeboreal get secret encryption-key-v2 -o jsonpath='{.data.key}' | base64 -d)
POD=$(kubectl -n cafeboreal get pod -l app=postgres -o jsonpath='{.items[0].metadata.name}')

kubectl -n cafeboreal exec -i "$POD" -- env OLD="$OLD" NEW="$NEW" bash -c '
  psql -U cafeboreal -d cafeboreal -v ON_ERROR_STOP=1 \
       -v "OLD_KEY='"'"'$OLD'"'"'" \
       -v "NEW_KEY='"'"'$NEW'"'"'" \
       -c "BEGIN;
           UPDATE cafeboreal.customers
              SET identidad_cifrada = pgp_sym_encrypt(
                     pgp_sym_decrypt(identidad_cifrada, :OLD_KEY),
                     :NEW_KEY, '"'"'cipher-algo=aes256'"'"'),
                  updated_at = NOW();
           COMMIT;"
'
```

### Paso 4 — Actualizar la referencia de la API

En el Deployment de `customers-api` (Sección 3), cambiar la ref del Secret:

```yaml
env:
  - name: ENC_KEY
    valueFrom:
      secretKeyRef:
        name: encryption-key-v2   # antes: encryption-key-v1
        key: key
```

Aplicar con `kubectl apply -f ...` — Kubernetes hace RollingUpdate; la API arranca leyendo `v2`.

### Paso 5 — Verificar

```bash
# Con la NUEVA clave, todo se descifra
kubectl -n cafeboreal exec -i "$POD" -- env NEW="$NEW" bash -c '
  psql -U cafeboreal -d cafeboreal \
       -v "NEW_KEY='"'"'$NEW'"'"'" \
       -c "SELECT id, nombre,
                  cafeboreal.decrypt_identity(identidad_cifrada, :NEW_KEY)
             FROM cafeboreal.customers LIMIT 3;"'

# Con la VIEJA, ya no se puede descifrar (ERROR esperado)
kubectl -n cafeboreal exec -i "$POD" -- env OLD="$OLD" bash -c '
  psql -U cafeboreal -d cafeboreal \
       -v "OLD_KEY='"'"'$OLD'"'"'" \
       -c "SELECT cafeboreal.decrypt_identity(identidad_cifrada, :OLD_KEY)
             FROM cafeboreal.customers LIMIT 1;"'
# → ERROR: Wrong key or corrupt data
```

### Paso 6 — Retirar la clave vieja (después de 90 días)

```bash
kubectl -n cafeboreal label secret encryption-key-v1 status=retired
# Eventualmente:
kubectl -n cafeboreal delete secret encryption-key-v1
```

Actualizar `deploy/k8s/10-encryption-key-secret.yaml` en git para reflejar el retiro (o borrar el archivo).

---

## Rollback

Si el paso 4 falla y la nueva API no arranca:

```bash
# Revertir el Deployment a la versión anterior (usa v1)
kubectl -n cafeboreal rollout undo deployment/customers-api
```

Los datos ya están cifrados con `v2`, así que **no hay que re-cifrar hacia atrás** si `v1` aún existe. El Secret `v1` no se ha usado para re-cifrar, y como los datos ya están en `v2`, con `v1` ya no se descifran. Por eso el rollback solo funciona si `v1` sigue vigente y **antes** de correr el paso 3. Después del paso 3, el rollback es "restore del último dump previo a la rotación".

**Práctica recomendada:** correr `deploy/backup/backup.sh` inmediatamente antes del paso 3.

---

## Registro de rotaciones

| Fecha | De | A | Motivo | Responsable | Evidencia |
|-------|----|----|--------|-------------|-----------|
| 2026-08-13 | — | v1 (inicial) | Setup inicial del examen. | Arce & Solis | `deploy/k8s/10-encryption-key-secret.yaml` |
| _(fecha)_ | v1 | v2 | Rotación simulada exigida por el examen. | _(pendiente Sección 4)_ | `evidence/seccion-4/rotacion.txt` |
