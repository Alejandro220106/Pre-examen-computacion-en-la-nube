# Café Boreal S.R.L. — Examen Integrador ITI-522

Práctica integradora de Computación en la Nube. Sistema de gestión para MiPyME cafetera con arquitectura híbrida (microservicios + legado) desplegada en una única VM Linux, reproducible por scripts.

**Equipo:** Luis Alejandro Arce Araya · Jose Andrés Solis Gamboa
**Profesor:** Andrés Joseph Jimenez Leandro
**Fecha:** 2026-08-13
**Frase única antifraude:** `Café Boreal ITI-522 — Arce & Solis — 13/08/2026`

---

## Stack

| Capa | Tecnología |
|------|------------|
| VM | Ubuntu Server 26.04 LTS · 4 vCPU / 12 GB / 80 GB en VirtualBox |
| Orquestador | k3s (Kubernetes ligero, single-node, Traefik deshabilitado) |
| Persistencia microservicios | PostgreSQL 16 (Deployment+PVC) |
| Cifrado identidad | AES-256 vía `pgp_sym_encrypt`, clave 256-bit en Secret K8s |
| Microservicios | Node.js 20 / Express, contenedores no-root, 3 APIs |
| Ingress | ingress-nginx v1.11.2 baremetal (hostPort 8080/8443) |
| Legado | LAMP nativo: Apache + PHP + MariaDB (equivalente XAMPP en Ubuntu) |
| Proxy frontal | Nginx + TLS autofirmado (HTTPS obligatorio, HTTP→HTTPS 301) |
| Observabilidad | Prometheus 2.54 + cAdvisor + Loki 3.1 + Promtail + Grafana 11.2 |
| Frontend | HTML/CSS/JS vanilla, PWA con service worker, mobile-first |

---

## Estructura del repo

```
.
├── source/
│   ├── catalog-api/        # Microservicio productos (Node/Express)
│   ├── orders-api/         # Microservicio pedidos
│   ├── customers-api/      # Microservicio clientes (con cifrado)
│   ├── frontend/           # Panel Admin PWA
│   └── legacy-inventory/   # Apache + PHP + MariaDB
├── deploy/
│   ├── k8s/                # 15 manifests (base, APIs, ingress, monitoring, backup)
│   ├── nginx/              # nginx.conf + certs (git-ignored)
│   ├── scripts/            # 15 scripts one-click
│   ├── seed/               # schema + seed (50 productos, 10 clientes)
│   └── backup/             # backup.sh + restore.sh
├── docs/
│   ├── diagrams/           # Mermaid lógico + despliegue
│   ├── plan-seccion-1.md   # Plan detallado sección 1
│   ├── install-ubuntu.md   # Guía Subiquity paso a paso
│   ├── politica-datos.md   # 4 niveles de clasificación + matriz controles
│   ├── rotacion-clave.md   # Procedimiento de rotación
│   ├── threat-model.md     # STRIDE por componente
│   ├── hardening.md        # Controles consolidados
│   ├── runbook.md          # 10 secciones operacionales
│   ├── sla-comparativa.md  # SLOs + tabla on-prem/IaaS/PaaS/Híbrido
│   ├── entrega.md          # Guía de export VM + hash + video
│   └── bitacora.md         # Log cronológico
├── evidence/               # Capturas y salidas por sección
├── CHANGELOG.md            # Entrada por tag
├── .gitignore              # excluye certs, secrets, dumps, VDIs
└── .gitattributes          # LF en scripts/YAML para compatibilidad Linux
```

---

## Arranque rápido

**Prerequisito:** VM Ubuntu 26.04 (o 22.04 / Debian 12) creada. Ver `docs/install-ubuntu.md` y `deploy/scripts/vbox-create-vm.ps1`.

```bash
# Dentro de la VM, tras el primer login:
sudo apt-get update && sudo apt-get install -y git
git clone https://github.com/Alejandro220106/Pre-examen-computacion-en-la-nube.git
cd Pre-examen-computacion-en-la-nube

# Opción A — TODO en un comando (~15-25 min):
sudo bash deploy/scripts/all.sh

# Opción B — por sección (recomendado en primer intento):
sudo bash deploy/scripts/00-prep-vm.sh            # v1
sudo bash deploy/scripts/01-install-docker-k3s.sh
# (log-out / log-in para grupo docker)
sudo bash deploy/scripts/02-tls-certs.sh
sudo bash deploy/scripts/03-nginx.sh
bash      deploy/scripts/04-postgres.sh
bash      deploy/scripts/99-smoke-test.sh         # ← 15/15 esperado

sudo bash deploy/scripts/05-install-ingress-nginx.sh
bash      deploy/scripts/10-seed.sh               # v2
bash      deploy/scripts/20-deploy-apis.sh        # v3
bash      deploy/scripts/21-smoke-test-apis.sh    # ← 12/12 esperado
sudo bash deploy/scripts/30-install-legacy.sh     # v4
bash      deploy/scripts/50-install-monitoring.sh # v5
kubectl apply -f deploy/k8s/40-backup-cronjob.yaml
sudo bash deploy/scripts/60-deploy-frontend.sh    # v6
```

Después:
- **Panel Admin:** `https://localhost/` (o `https://127.0.0.1:8443` desde el host via port-forward)
- **APIs:** `https://localhost/api/{catalog,customers,orders}/healthz`
- **Legado:** `https://localhost/legacy/inventory[?sku=CB-CAF-001]`
- **Grafana:** `http://<ip-vm>:30555` (admin / cafeboreal2026)

---

## Ramas y tags

- `main` — estable
- `exam` — trabajo de la sesión
- Tags anotados: `v1-Infraestructura`, `v2-Datos`, `v3-Servicios`, `v4-Seguridad`, `v5-Observabilidad`, `v6-Docs`

Detalle de cada tag en [CHANGELOG.md](CHANGELOG.md).

---

## Verificación

**Cifrado de identidad — evidencia clave del examen:**

```bash
# Mismo cliente visto desde la API (EN CLARO):
curl -sk https://localhost/api/customers/1

# Mismo cliente visto desde un SELECT directo (CIFRADO bytea):
POD=$(kubectl -n cafeboreal get pod -l app=postgres -o jsonpath='{.items[0].metadata.name}')
kubectl -n cafeboreal exec "$POD" -- \
  psql -U cafeboreal -d cafeboreal -c \
  "SELECT id, nombre, encode(identidad_cifrada,'base64') FROM cafeboreal.customers WHERE id=1;"
```

**Prueba de carga (Sección 5):**
```bash
bash deploy/scripts/51-load-test.sh          # 2 perfiles, reportes en evidence/seccion-5/
```

**Rotación de clave (Sección 4):**
```bash
bash deploy/scripts/40-rotate-key.sh
```

---

## Documentación clave

| Documento | Contenido |
|---|---|
| [docs/install-ubuntu.md](docs/install-ubuntu.md) | Paso a paso del instalador Ubuntu |
| [docs/plan-seccion-1.md](docs/plan-seccion-1.md) | Plan detallado + decisiones justificadas |
| [docs/politica-datos.md](docs/politica-datos.md) | 4 niveles + matriz de controles |
| [docs/threat-model.md](docs/threat-model.md) | STRIDE por componente |
| [docs/hardening.md](docs/hardening.md) | Controles agrupados por capa |
| [docs/rotacion-clave.md](docs/rotacion-clave.md) | Procedimiento paso a paso |
| [docs/runbook.md](docs/runbook.md) | Operación día-a-día |
| [docs/sla-comparativa.md](docs/sla-comparativa.md) | SLOs + on-prem vs IaaS vs PaaS vs Híbrido |
| [docs/entrega.md](docs/entrega.md) | Export OVA + SHA256 + video |
| [docs/diagrams/](docs/diagrams/) | Diagramas Mermaid |
