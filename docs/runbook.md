# Runbook operacional — Café Boreal

Instrucciones de operación día-a-día. Público objetivo: operador con acceso SSH a la VM.

---

## 1. Arranque desde cero (VM recién importada)

```bash
git clone https://github.com/Alejandro220106/Pre-examen-computacion-en-la-nube.git
cd Pre-examen-computacion-en-la-nube

# Sección 1 (infra)
sudo bash deploy/scripts/00-prep-vm.sh
sudo bash deploy/scripts/01-install-docker-k3s.sh
# ⚠️ log-out / log-in para el grupo docker
sudo bash deploy/scripts/02-tls-certs.sh
sudo bash deploy/scripts/03-nginx.sh
bash deploy/scripts/04-postgres.sh
bash deploy/scripts/99-smoke-test.sh

# Sección 2 (datos)
bash deploy/scripts/10-seed.sh

# Sección 3 (servicios)
sudo bash deploy/scripts/05-install-ingress-nginx.sh
bash deploy/scripts/20-deploy-apis.sh
bash deploy/scripts/21-smoke-test-apis.sh

# Sección 4 (legacy)
sudo bash deploy/scripts/30-install-legacy.sh

# Sección 5 (observabilidad)
bash deploy/scripts/50-install-monitoring.sh
kubectl apply -f deploy/k8s/40-backup-cronjob.yaml

# Sección 6 (frontend)
sudo bash deploy/scripts/60-deploy-frontend.sh
```

Después: `https://<ip-de-la-vm>/` (o `https://127.0.0.1:8443` via port-forward de VirtualBox).

---

## 2. Health-checks manuales

```bash
# Todo en verde:
bash deploy/scripts/99-smoke-test.sh          # 15 checks infra
bash deploy/scripts/21-smoke-test-apis.sh     # 12 checks APIs

# Rápido, por servicio:
curl -k https://localhost/api/catalog/healthz
curl -k https://localhost/api/customers/healthz
curl -k https://localhost/api/orders/healthz
curl -k https://localhost/legacy/healthz

# Cluster:
kubectl get pods -A -o wide
kubectl top nodes; kubectl top pods -A
```

---

## 3. Backup y restore

```bash
# Dump manual (rotación default keep=5)
bash deploy/backup/backup.sh

# Dump manual keep=20
bash deploy/backup/backup.sh --keep 20

# Restore del último dump
bash deploy/backup/restore.sh

# Restore de uno específico
bash deploy/backup/restore.sh deploy/backup/dumps/cafeboreal_20260813-235959.sql.gz
```

Backups automáticos vía CronJob K8s corren a las 03:00 y guardan en el PVC `postgres-backups` (ver con `kubectl -n cafeboreal exec -it <pg-pod> -- ls /backups` … montar en el pod si se necesita).

---

## 4. Rotación de clave de cifrado

```bash
bash deploy/scripts/40-rotate-key.sh
```

Ejecuta los 5 pasos: genera v2, backup, re-cifra, actualiza deployment, verifica.
Ante rollback ver `docs/rotacion-clave.md` §Rollback.

---

## 5. Renovar certificado TLS

```bash
sudo bash deploy/scripts/02-tls-certs.sh --force
sudo bash deploy/scripts/03-nginx.sh
```

---

## 6. Actualizar código de una API

```bash
# Editar código en source/<api>/
docker build -t cafeboreal/catalog-api:v1 source/catalog-api
docker save cafeboreal/catalog-api:v1 | sudo k3s ctr images import -
kubectl -n cafeboreal rollout restart deploy/catalog-api
kubectl -n cafeboreal rollout status  deploy/catalog-api
```

Para nueva versión (mejor práctica):
```bash
docker build -t cafeboreal/catalog-api:v2 source/catalog-api
docker save cafeboreal/catalog-api:v2 | sudo k3s ctr images import -
kubectl -n cafeboreal set image deploy/catalog-api api=cafeboreal/catalog-api:v2
```

---

## 7. Consultar logs

```bash
# Logs recientes de un pod
kubectl -n cafeboreal logs -l app=customers-api --tail=100 -f

# Logs vía Loki desde Grafana (http://<vm>:30555 → Explore → datasource Loki)
{namespace="cafeboreal"}                          # todo
{namespace="cafeboreal", app="customers-api"}     # una app
{namespace="cafeboreal"} |= "error"               # con filtro texto
```

---

## 8. Usuarios y roles (aplicación)

Panel Admin: por ahora **sin autenticación** (out-of-scope del examen).
Recomendación: activar auth básico en Nginx antes de exponer más allá de localhost:

```bash
sudo htpasswd -c /etc/nginx/.htpasswd admin
# Añadir a la location / en /etc/nginx/nginx.conf:
#   auth_basic "Café Boreal — Admin";
#   auth_basic_user_file /etc/nginx/.htpasswd;
sudo systemctl reload nginx
```

---

## 9. Apagado limpio de la VM

```bash
# Detener stacks (opcional, para dump consistente antes de exportar OVA)
kubectl -n cafeboreal scale deploy --all --replicas=0
sleep 5
bash deploy/backup/backup.sh              # dump final
sudo systemctl poweroff
```

---

## 10. Problemas comunes

| Síntoma | Causa | Fix |
|---|---|---|
| `kubectl get nodes` NotReady | k3s aún arranca | esperar 30s; `sudo systemctl status k3s` |
| Postgres CrashLoopBackOff | PVC corrupto | `kubectl -n cafeboreal delete pvc postgres-data`, reejecutar `04-postgres.sh` (pierde datos) |
| API 500 "current transaction is aborted" | trigger mal creado | reejecutar `10-seed.sh` sin `01-seed.sql` (solo schema) |
| customers-api CrashLoopBackOff con "ENC_KEY no está definida" | Secret no aplicado | `kubectl apply -f deploy/k8s/10-encryption-key-secret.yaml` |
| Nginx 502 en `/api/*` | ingress-nginx no arrancó | `kubectl -n ingress-nginx get pod`; reejecutar `05-install-ingress-nginx.sh` |
| Grafana muestra "No data" | Prometheus aún no scrapeó | esperar 30-60s tras deploy |
