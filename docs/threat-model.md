# Threat Model — Café Boreal (STRIDE)

**Metodología:** STRIDE (Spoofing / Tampering / Repudiation / Information Disclosure / Denial of Service / Elevation of Privilege).
**Alcance:** VM única con k3s + microservicios + BD Postgres + legado Apache/PHP/MariaDB + Nginx frontal.
**Fecha:** 2026-08-13.

---

## 1. Componentes y superficies

| ID | Componente | Interfaz expuesta | Se comunica con |
|----|------------|-------------------|-----------------|
| C1 | Nginx frontal (host) | :80/:443 → Internet/LAN | C2, C6 |
| C2 | Ingress-nginx (k3s) | :8080/:8443 (loopback) | C3, C4, C5 |
| C3 | catalog-api | ClusterIP:80 | C7 |
| C4 | customers-api | ClusterIP:80 | C7, S1 |
| C5 | orders-api | ClusterIP:80 | C7 |
| C6 | Apache legacy | 127.0.0.1:8081 | C8 |
| C7 | PostgreSQL | ClusterIP:5432 | — |
| C8 | MariaDB | 127.0.0.1:3306 | — |
| C9 | Grafana / Prometheus / Loki | NodePort (loopback via kubectl port-forward) | — |
| S1 | Secret `encryption-key-v1` | K8s API (RBAC namespace) | — |
| S2 | Secret `postgres-credentials` | K8s API | — |
| S3 | Cert TLS servidor | `/etc/nginx/certs/` chmod 600 | — |

---

## 2. Matriz STRIDE por componente

Leyenda: **A** = alto, **M** = medio, **B** = bajo. Cada celda: `<riesgo>` — `<mitigación implementada>` / `<residual>`.

### C1 — Nginx frontal (superficie más expuesta)

| Amenaza | Riesgo | Mitigación | Residual |
|---|---|---|---|
| **S** — Suplantación de identidad del servidor | M | TLS con cert autofirmado; CA local documentada en runbook para importar en clientes. | En producción migrar a Let's Encrypt (fuera de alcance del examen). |
| **T** — Tampering en tránsito | B | TLS 1.2/1.3 obligatorio; redirect 80→443. | — |
| **R** — Repudio de peticiones | M | Access log con `$time_local`, `$remote_addr`, `$request`, `$request_time`. | Faltan logs firmados / WORM. |
| **I** — Information Disclosure (banner, versiones) | B | `server_tokens off`, HSTS. | — |
| **D** — DoS a nivel HTTP | M | UFW rate-limit; `worker_connections 1024`. | Sin WAF; laboratorio sin protección DDoS externa. |
| **E** — Escalamiento vía LFI/RCE en Nginx | B | Nginx corre como `www-data`; sin scripts server-side; solo reverse-proxy. | — |

### C3/C4/C5 — Microservicios (Node/Express)

| Amenaza | Riesgo | Mitigación | Residual |
|---|---|---|---|
| **S** — Suplantación cliente→API | A | Actualmente ninguna (examen). | **Añadir autenticación JWT / API key en producción**. |
| **T** — Modificación de datos vía inyección SQL | A | 100 % de queries parametrizadas (`pg`, `$1..$N`); ORM implícito. | — |
| **R** — Repudio de acciones destructivas (DELETE) | M | Log de acceso por API + log de aplicación con método/path. | Faltan usuarios individuales (todo es `cafeboreal`). |
| **I** — Filtración de identidad de clientes en logs | A | Emails enmascarados (`m***@***.cr`); identidad **nunca** se loggea. | — |
| **I** — Filtración de BD vía compromiso de la clave | A | Clave en Secret K8s namespace-scoped; rotable; RBAC restringe acceso. | Un compromiso root de la VM sí obtiene la clave. |
| **D** — DoS por payload gigante | B | `express.json({ limit: '256kb' })`; limits K8s cortan CPU/mem. | — |
| **E** — Escalamiento contenedor→host | B | `runAsNonRoot`, `runAsUser: 1000`, `drop: [ALL]`, `readOnlyRootFilesystem`. | — |

### C6 — Apache/PHP legado

| Amenaza | Riesgo | Mitigación | Residual |
|---|---|---|---|
| **S** — Suplantación (bypass Nginx) | M | Apache escucha SOLO en `127.0.0.1:8081`; UFW no permite 8081 externo. | — |
| **T** — SQL injection en `/legacy/inventory` | A | PDO con prepared statements; user MariaDB `cafeboreal_ro` solo tiene `SELECT`. | — |
| **R** — Repudio | M | Logs Apache combined. | — |
| **I** — Exposición de código fuente PHP | B | `<FilesMatch>` bloquea `.env`, `.sql`, `.conf`, `.md`, `.log`. | — |
| **D** — DoS por hilos MPM | B | Recursos de la VM finita; en un ataque real caería. | — |
| **E** — Path traversal / LFI | B | `Options -Indexes`; `FallbackResource` fija punto de entrada. | — |

### C7/C8 — Bases de datos

| Amenaza | Riesgo | Mitigación | Residual |
|---|---|---|---|
| **S** — Suplantación cliente DB | M | Postgres `md5`/scram; MariaDB user separado y read-only para la API. | — |
| **T** — Modificación no autorizada | M | Grants mínimos; MariaDB user `cafeboreal_ro` sin `INSERT/UPDATE/DELETE`. | Postgres user es dueño; en producción separar por servicio. |
| **R** — Repudio | M | `log_statement=ddl` no habilitado por default; en producción activar audit. | Faltan auditlogs. |
| **I** — Lectura directa del data-at-rest | A | Identidad cifrada AES-256 (pgcrypto); PVC en filesystem local del host. | El host mismo si se compromisa expone claves. |
| **D** — Agotamiento de conexiones | B | Pool 5 por API × 2 réplicas × 3 = 30; max_connections default 100. | — |
| **E** — Ejecución de código vía extensión | B | Solo `pgcrypto` habilitada; sin plpython/plperl. | — |

### S1/S2/S3 — Secretos

| Amenaza | Riesgo | Mitigación | Residual |
|---|---|---|---|
| **S/E** — Acceso a Secret desde otro namespace | B | Secrets viven en `cafeboreal`; sin roles cross-namespace. | — |
| **I** — Exposición en git | A | `.gitignore` excluye `*.key`, `*.crt`, `certs/`; `secret-*.yaml` reales excluidos, solo `.example.yaml` commiteable. **Excepción documentada**: en este examen el Secret `encryption-key-v1` va commiteado por reproducibilidad — advertido en el header del archivo. | En producción: sealed-secrets / SOPS / Vault. |
| **T** — Manipulación del cert | B | `chmod 600` en la key privada; owner root. | — |

---

## 3. Amenazas top-3 (prioridad de trabajo posterior al examen)

1. **Autenticación en las APIs (S)** — el examen no lo requiere pero es la brecha más grande. Añadir JWT (issuer = panel admin) o mTLS entre Ingress y APIs.
2. **Rotación real de claves con sealed-secrets** — hoy commiteamos el Secret; con `bitnami-labs/sealed-secrets` se puede committear sin exponer el material.
3. **Segmentación de red K8s (NetworkPolicy)** — hoy cualquier pod puede hablar con cualquier pod. Restringir `catalog-api → postgres`, `orders-api → postgres`, `customers-api → postgres+secret`, y bloquear todo lo demás.

---

## 4. Suposiciones y fuera-de-alcance

- **Host físico confiado**: se asume que el host de VirtualBox no está comprometido; si lo estuviera, el atacante lee toda la memoria del guest.
- **Red confiada** (NAT interna): el examen corre en una VM local, no en Internet.
- **Sin secretos de terceros**: no hay integración con Stripe, SendGrid, etc.
- **Cumplimiento Ley 8968 (CR)**: se cubre el requisito de cifrado de datos sensibles; los demás (aviso al titular, registro ante PRODHAB) están fuera del alcance técnico.
