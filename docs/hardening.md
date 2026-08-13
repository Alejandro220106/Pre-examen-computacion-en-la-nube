# Hardening consolidado — Café Boreal

Todos los controles aplicados en la VM, agrupados por capa. Los scripts en `deploy/scripts/` los aplican de forma reproducible.

---

## 1. Sistema operativo

| Control | Aplicado por | Verificación |
|---|---|---|
| UFW en modo estricto (default deny in) | `00-prep-vm.sh` | `sudo ufw status verbose` |
| Solo puertos 22/80/443 abiertos al exterior | `00-prep-vm.sh` | idem |
| `PermitRootLogin no` en SSH | `00-prep-vm.sh` | `sshd -T \| grep permitrootlogin` |
| Actualización de índices `apt-get update` | `00-prep-vm.sh` | — |
| Usuario `cafeboreal` no-root con sudo | Instalador Ubuntu | `id cafeboreal` |
| Cgroups v2 (default en 26.04) | Kernel | `mount \| grep cgroup2` |

## 2. Contenedores / Kubernetes

| Control | Dónde | Notas |
|---|---|---|
| `runAsNonRoot: true` | Todos los Deployments | Postgres uid 999; APIs uid 1000. |
| `runAsUser` explícito | idem | Evita depender del USER del Dockerfile. |
| `allowPrivilegeEscalation: false` | Todos | — |
| `readOnlyRootFilesystem: true` | Las 3 APIs | Postgres necesita RW en PGDATA. |
| `capabilities: drop: [ALL]` | Todos | Ninguna cap Linux extra. |
| `imagePullPolicy: IfNotPresent` | Todos | Evita pulls no controlados. |
| Requests + limits CPU/memoria | Todos | Cortan container escape por consumo. |
| Probes readiness + liveness | Todas las APIs y Postgres | `pg_isready` y HTTP `/healthz`. |
| Namespace dedicado `cafeboreal` | Todo lo del proyecto | Aísla RBAC por defecto. |
| Traefik deshabilitado en k3s | `01-install-docker-k3s.sh` | Evita superficie extra. |
| Ingress-nginx en `hostPort` explícito | `05-install-ingress-nginx.sh` | No expone servicelb por defecto. |

## 3. Bases de datos

### PostgreSQL
- Solo `ClusterIP` — no accesible desde fuera del cluster.
- Password en Secret K8s (`postgres-credentials`).
- Un solo usuario `cafeboreal` (en producción se separaría por microservicio).
- Extensión `pgcrypto` habilitada; funciones helper con `SECURITY INVOKER` implícito.

### MariaDB (legacy)
- `bind-address = 127.0.0.1` — solo loopback.
- Usuario dedicado `cafeboreal_ro` con **solo `SELECT`** sobre `cafeboreal_legacy.*`.
- Password separado de root.
- Ejecutar `mysql_secure_installation` opcional (deja el root sin password remoto por default en apt-install).

## 4. Aplicaciones (APIs y PHP)

- **Prepared statements 100 %** — sin concatenación SQL.
- **Límite de body** — 256 KB en Node (`express.json({ limit: '256kb' })`); PHP con `post_max_size` default 8 M.
- **Enmascaramiento de datos sensibles en logs** — `customers-api` enmascara emails; nunca loggea la identidad.
- **Manejo de errores explícito** — no se envía stack trace al cliente.
- **Content-Type fijo** — `application/json; charset=utf-8`.

## 5. Nginx frontal

- `server_tokens off`.
- TLS 1.2 y 1.3 únicos protocolos habilitados.
- Ciphers `HIGH:!aNULL:!MD5`.
- HSTS: `max-age=31536000; includeSubDomains`.
- `X-Content-Type-Options nosniff`, `X-Frame-Options SAMEORIGIN`.
- Certificados con perms 600, owner root.

## 6. Apache legacy

- Vhost escucha únicamente en `127.0.0.1:8081`.
- Sitios default deshabilitados (`000-default.conf`, `default-ssl.conf`).
- `Options -Indexes`.
- `FilesMatch` bloquea archivos sensibles.

## 7. Secretos y claves

| Secreto | Tipo K8s | Rotación |
|---|---|---|
| `postgres-credentials` | Opaque | Manual; script equivalente al de `docs/rotacion-clave.md` — pendiente. |
| `encryption-key-v1` | Opaque | Automatizada por `40-rotate-key.sh`. |
| Cert TLS Nginx | Filesystem | `02-tls-certs.sh --force` regenera. |

## 8. Backup

- Dump gzip firmado por `gzip -t` para integridad.
- Rotación `--keep 5` por default.
- **El dump conserva el cifrado a nivel de columna** — perder el dump no expone identidades sin la clave.

## 9. Observabilidad como control de seguridad

- Loki + Promtail retienen logs de todos los pods, consultable por etiqueta desde Grafana.
- Prometheus recolecta métricas de cAdvisor (procesos por container) → detecta consumo anómalo.
- Grafana con dashboard mínimo; alertas fuera de alcance del examen.

---

## Chequeo rápido (evidencia)

```bash
sudo ufw status verbose
sshd -T | grep -E "permitrootlogin|passwordauth"
kubectl -n cafeboreal get deploy -o json | jq '.items[].spec.template.spec.containers[].securityContext'
sudo ss -tlnp | grep -E ":(22|80|443|8080|8443|8081|5432|3306)"
```

La salida esperada: puertos 22/80/443 sobre 0.0.0.0; 8080/8443 sobre 0.0.0.0 (ingress-nginx); 8081/3306 sobre 127.0.0.1; 5432 vía kube-proxy en el rango cluster.
