# CHANGELOG

Todos los cambios notables de este proyecto se documentan en este archivo, organizados por tag anotado (una entrada por sección del examen).

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).

---

## [v1-Infraestructura] — 2026-08-13

**Alcance:** Infraestructura base sobre VM Ubuntu 22.04 LTS.
**Responsables:** Luis Alejandro Arce Araya, Jose Andrés Solis Gamboa.

### Added
- Estructura de repositorio (`source/`, `deploy/`, `docs/`, `evidence/`).
- Scripts one-click en `deploy/scripts/` para preparar la VM: `00-prep-vm.sh`, `01-install-docker-k3s.sh`, `02-tls-certs.sh`, `03-nginx.sh`, `04-postgres.sh`, `99-smoke-test.sh`.
- Cluster K8s local con **k3s** (más ligero que minikube para 12 GB RAM).
- Contenedor **PostgreSQL 16** desplegado como Deployment + PVC + Service `ClusterIP` en namespace `cafeboreal`.
- **Nginx** frontal con TLS autofirmado (CA local + cert de servidor `localhost`); redirección `80 → 443`, gzip, cache de estáticos.
- Reglas UFW: solo `22/tcp`, `80/tcp`, `443/tcp`.
- Frase antifraude incrustada como comentario en `nginx.conf`.
- `docs/plan-seccion-1.md` con plan detallado, checklist y evidencias esperadas.
- `docs/bitacora.md` con hito inicial.
- `.gitignore` que excluye certificados, secretos, dumps y artefactos de VM.

### Verified
- `kubectl get nodes` → nodo Ready.
- `kubectl -n cafeboreal get pod` → postgres Running.
- `curl -kI https://localhost/` → 200 con header `Strict-Transport-Security`.
- Certificado presenta CN `localhost` firmado por la CA local `Cafe-Boreal-CA`.

---

## [v2-Datos] — 2026-08-13

**Alcance:** Modelo de datos, seeds reproducibles, cifrado de identidad, backup/restore, política de datos.
**Responsables:** Luis Alejandro Arce Araya, Jose Andrés Solis Gamboa.

### Added
- **Schema PostgreSQL** en `deploy/seed/00-schema.sql`: tablas `catalog`, `customers`, `orders`, `order_items` bajo el schema `cafeboreal`. Trigger de recálculo automático del total del pedido. Funciones helper `encrypt_identity` / `decrypt_identity` / `v_customers_plain` sobre `pgcrypto` con `pgp_sym_encrypt (cipher-algo=aes256)`.
- **Seed reproducible** en `deploy/seed/01-seed.sql`: **50 productos** (cafés, tés, pastelería, bebidas frías, accesorios, mercancía) y **10 clientes** costarricenses con identidad cifrada (AES-256, clave inyectada por psql `:ENC_KEY`). 5 pedidos de ejemplo. Todo idempotente vía `ON CONFLICT` y guardas.
- **Secret K8s `encryption-key-v1`** (`deploy/k8s/10-encryption-key-secret.yaml`) con clave AES-256 aleatoria base64. Etiquetada con `key-version=v1` para soportar rotación.
- **Script one-click `deploy/scripts/10-seed.sh`**: aplica el Secret, corre schema y seed, y muestra dos evidencias: (1) SELECT directo con la identidad como bytea/base64 (cifrada) y (2) el mismo cliente descifrado con la clave.
- **Backup/restore reproducibles** en `deploy/backup/`:
  - `backup.sh` → `pg_dump --clean --if-exists --no-owner` streamed a `.sql.gz` con timestamp; rotación configurable (`--keep N`, default 5); test de integridad `gzip -t`.
  - `restore.sh` → gunzip + psql en el pod; imprime conteos antes/después y verifica que el cifrado sobrevive.
- **`docs/politica-datos.md`** — Política de clasificación con **4 niveles** (Público / Interno / PII / Restringido) y matriz de controles de 10 filas; mapeo campo→nivel; roles y ciclo de vida del dato.
- **`docs/rotacion-clave.md`** — Procedimiento de rotación paso a paso (v1 → v2), incluyendo re-cifrado en línea, verificación con clave vieja (esperado ERROR), rollback y registro histórico.

### Verified
- SQL válido en Postgres 16 (revisión estática; ejecución en VM pendiente de Sección 1 corrida).
- Escapado de la clave en el seed pasa como parámetro psql `-v ENC_KEY="'...'"` — sin literales en el `.sql` versionado.

---

## [v3-Servicios] — 2026-08-13

**Alcance:** 3 microservicios Node.js/Express desplegados en k3s, expuestos por Ingress path-based.
**Responsables:** Luis Alejandro Arce Araya, Jose Andrés Solis Gamboa.

### Added
- **`source/catalog-api/`** — CRUD de productos: `GET /api/catalog[/id]`, `POST`, `PUT /:id`, `DELETE /:id` (soft delete), `GET /api/catalog/healthz`. Filtros `?activo=true&limit=N&offset=N`. Reserva SKU con `409` en duplicado.
- **`source/customers-api/`** — CRUD de clientes con **cifrado transparente de identidad**: la API recibe/entrega la identidad en claro; en BD se guarda como `pgp_sym_encrypt(:val, ENC_KEY, 'cipher-algo=aes256')`. Clave leída del Secret `encryption-key-v1` como env var. Enmascaramiento de email en logs (`m***@***.cr`) según [[politica-datos]] N3.
- **`source/orders-api/`** — Crear pedido con ítems en una transacción: valida cliente, valida producto activo, verifica stock, congela `precio_unitario` al del catálogo, descuenta stock. `PATCH /:id/estado` con validación de estados. El trigger de la BD mantiene `orders.total` sincronizado.
- **Dockerfiles** patrón clase (`node:20-alpine`, `USER node` no-root, `readOnlyRootFilesystem`, `drop: [ALL]` caps).
- **`deploy/k8s/20-apis-configmap.yaml`** — Config compartida (host/user/db/port). Sin secretos.
- **`deploy/k8s/21|22|23-*.yaml`** — Deployments (2 réplicas, RollingUpdate maxUnavailable=0), Services ClusterIP, probes readiness+liveness sobre `/healthz`, requests 50m/64Mi, limits 300m/192Mi, securityContext hardened.
- **`deploy/k8s/24-ingress.yaml`** — Ingress ingress-nginx path-based: `/api/catalog|customers|orders`; con y sin host `localhost` para funcionar por IP y por nombre.
- **`deploy/scripts/05-install-ingress-nginx.sh`** — Instala ingress-nginx v1.11.2 baremetal, patch a `hostNetwork` + `hostPort 8080/8443` para que el Nginx del host haga `proxy_pass` a `127.0.0.1:8080`.
- **`deploy/scripts/20-deploy-apis.sh`** — `docker build` + `k3s ctr images import` + `kubectl apply`. Todo idempotente.
- **`deploy/scripts/21-smoke-test-apis.sh`** — 12 checks: healthz por Ingress e HTTPS del host, conteos ≥50/≥10 tras seed, CRUD end-to-end (POST→GET→DELETE), evidencia lado a lado de API-en-claro vs BD-cifrada.

### Notes
- Las APIs asumen que la BD tiene ya el schema (`00-schema.sql`) y las funciones `encrypt_identity` / `decrypt_identity` (creadas en v2). Correr `deploy/scripts/10-seed.sh` antes de `20-deploy-apis.sh`.
- El Secret `encryption-key-v1` debe existir en el namespace `cafeboreal` antes de que `customers-api` arranque; si falta, la app hace `process.exit(1)` con log claro.

---

## [v4-Seguridad] — 2026-08-13

**Alcance:** Módulo legado LAMP, integración con Nginx frontal, threat model, hardening consolidado, rotación de clave ejecutable.

### Added
- **`source/legacy-inventory/`** — Apache + PHP + MariaDB. Endpoint `GET /legacy/inventory[?sku=X]` con PDO prepared statements, usuario MariaDB `cafeboreal_ro` **solo con SELECT**. `/legacy/healthz` incluido. Vhost escucha SOLO en `127.0.0.1:8081` (loopback) — el Nginx del host hace TLS termination y proxy.
- **`deploy/scripts/30-install-legacy.sh`** — `apt install` LAMP nativo (equivalente XAMPP en Ubuntu), aplica schema+seed MariaDB, deshabilita default Apache en :80/:443 para no chocar con Nginx del host.
- **`docs/threat-model.md`** — STRIDE por componente (C1 Nginx, C2 Ingress, C3-C5 APIs, C6 Apache, C7-C8 DBs, S1-S3 secretos) con celdas riesgo/mitigación/residual y top-3 mejoras post-examen.
- **`docs/hardening.md`** — controles agrupados por capa (SO / K8s / DBs / apps / Nginx / Apache / secretos / backup / observabilidad) con comandos de verificación.
- **`deploy/scripts/40-rotate-key.sh`** — rotación automatizada de la clave: genera v2, backup preventivo, re-cifra transaccionalmente, patch del Deployment, verifica éxito con v2 y falla esperada con v1.

---

## [v5-Observabilidad] — 2026-08-13

**Alcance:** Stack completo de métricas + logs + dashboards, pruebas de carga, backups automatizados.

### Added
- **`deploy/k8s/30-monitoring-namespace.yaml`** — Namespace dedicado.
- **`deploy/k8s/31-prometheus.yaml`** — Prometheus 2.54.1 con RBAC (ServiceAccount + ClusterRole), scrape jobs: `kubelet-cadvisor`, `kubelet`, `kubernetes-apiservers`, `kubernetes-pods` (por annotations). Retención 7d, storage 2Gi emptyDir.
- **`deploy/k8s/32-loki.yaml`** — Loki 3.1.1 single-binary con filesystem storage y schema v13/tsdb. ReadinessProbe sobre `/ready`.
- **`deploy/k8s/33-promtail.yaml`** — DaemonSet Promtail 3.1.1 leyendo `/var/log/pods` con relabel para namespace/app/pod/container. Envía a `loki.monitoring.svc:3100`.
- **`deploy/k8s/34-grafana.yaml`** — Grafana 11.2.0 en NodePort 30555, datasources Prometheus+Loki autoprovisionados, dashboard "Café Boreal — Overview" (CPU/mem por pod, errores 5xx ingress, panel de logs Loki) embebido en ConfigMap. Auth anónimo con rol Viewer para grabaciones sin login.
- **`deploy/scripts/50-install-monitoring.sh`** — orquesta el deploy de las 4 piezas, espera rollout de cada una.
- **`deploy/scripts/51-load-test.sh`** — **2 perfiles** de prueba con `ab`:
  - P1 (baja): 100 req, concurrencia 5 sobre `/api/catalog`.
  - P2 (alta): 2 × 1000 req concurrencia 25 en paralelo sobre catalog + customers.
  - Reportes a `evidence/seccion-5/`, resumen con Complete/Failed/RPS/p95 al final.
- **`deploy/k8s/40-backup-cronjob.yaml`** — CronJob diario 03:00 con `pg_dump | gzip`, PVC `postgres-backups` 2Gi, rotación keep=7. Complementario al `backup.sh` manual del host.

---

## [v6-Docs] — 2026-08-13

**Alcance:** Documentación final, frontend PWA, guía de entrega.

### Added
- **`source/frontend/`** — Panel Admin SPA en HTML/CSS/JS puro, mobile-first, PWA con manifest + service worker (cache-first estáticos, network-first APIs).
  - Vistas: Productos (CRUD con cards), Pedidos (crear con múltiples ítems, ver detalle, cambiar estado), Clientes (identidad en claro), Legado (comparación existencias legacy vs stock catálogo con delta), About (frase antifraude).
  - Diseño coffee-brown coherente con la marca.
- **`deploy/scripts/60-deploy-frontend.sh`** — despliega a `/var/www/cafeboreal` y recarga Nginx.
- **`docs/diagrams/arquitectura-logica.md`** — diagrama Mermaid de componentes y flujos de datos.
- **`docs/diagrams/arquitectura-despliegue.md`** — diagrama Mermaid del despliegue físico en la VM (host procs + k3s namespaces), tabla de puertos.
- **`docs/runbook.md`** — 10 secciones operacionales: arranque, healthcheck, backup/restore, rotación clave, renovar TLS, actualizar API, logs, roles, apagado, troubleshooting.
- **`docs/sla-comparativa.md`** — SLIs/SLOs con **4 métricas** (disponibilidad 99.5%, p95 ≤300ms, MTTR ≤30min, durabilidad 100%), presupuesto de error y consecuencias; **tabla comparativa on-prem vs IaaS vs PaaS vs Híbrido** de 12 dimensiones; **conclusión argumentada** en dos fases (año 1 híbrido, año 2 PaaS puro) con justificación técnico-económica.
- **`docs/entrega.md`** — checklist completo de export VM (VBoxManage export OVA con manifest), compactado del VDI, hash SHA-256, contenido del video ≤3 min con guion por segundos, estructura del entregable final y comandos git para tag v6 y merge exam→main.

