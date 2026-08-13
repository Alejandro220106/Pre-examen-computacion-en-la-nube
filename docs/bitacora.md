# Bitácora de la sesión

Registro cronológico de hitos, decisiones y commits del examen integrador Café Boreal.

| # | Fecha | Hora | Sección | Responsable | Hito |
|---|-------|------|---------|-------------|------|
| 1 | 2026-08-13 | — | v1 | Arce + Solis | Repositorio creado, clonado localmente y scaffolding inicial (source/, deploy/, docs/, evidence/). |
| 2 | 2026-08-13 | — | v1 | Arce + Solis | Decisión de stack: Postgres + k3s + MariaDB legacy. Frase antifraude acordada. |
| 3 | 2026-08-13 | — | v1 | Arce + Solis | Escritos scripts one-click `00`–`04` + `99-smoke-test`; nginx.conf con TLS y rutas /api/*, /legacy/*; manifests K8s para Postgres. |
| 4 | 2026-08-13 | — | v1 | — | *(pendiente)* Ejecución en VM: instalar Docker+k3s, generar certs, arrancar Nginx, desplegar Postgres, correr smoke test. |
| 5 | 2026-08-13 | — | v1 | — | *(pendiente)* Capturar evidencias en `evidence/seccion-1/` y crear tag anotado `v1-Infraestructura`. |
| 6 | 2026-08-13 | — | — | Jose | VM `cafe-boreal-vm` creada en VirtualBox (4 vCPU, 12 GB, 80 GB VDI, NAT con port-forwards 2222/8080/8443) vía `deploy/scripts/vbox-create-vm.ps1` y arrancada con ISO Ubuntu 26.04. Instalación en curso. |
| 7 | 2026-08-13 | — | v2 | Arce + Solis | Secret K8s `encryption-key-v1` con clave AES-256 aleatoria + schema Postgres (`00-schema.sql`) con pgcrypto y funciones helper de cifrado. |
| 8 | 2026-08-13 | — | v2 | Arce + Solis | Seed reproducible: 50 productos temáticos y 10 clientes con identidad cifrada AES-256. 5 pedidos de ejemplo. |
| 9 | 2026-08-13 | — | v2 | Arce + Solis | Scripts `10-seed.sh`, `backup.sh`, `restore.sh` (con rotación por --keep y verificación post-restore). |
| 10 | 2026-08-13 | — | v2 | Arce + Solis | Política de clasificación de datos (4 niveles) y procedimiento de rotación de clave documentados. |
| 11 | 2026-08-13 | — | v3 | Arce + Solis | Tres microservicios Node.js/Express (`catalog`, `customers`, `orders`) con `pg`, healthz, CRUD completo, transacción de creación de pedido con validación de stock. |
| 12 | 2026-08-13 | — | v3 | Arce + Solis | Dockerfiles no-root (`node:20-alpine` + `USER node`) siguiendo patrón de `api-js-container` de clase. |
| 13 | 2026-08-13 | — | v3 | Arce + Solis | Manifests K8s: ConfigMap, 3 Deployments (2 réplicas, probes, limits/requests, securityContext hardened), Services ClusterIP, Ingress path-based. |
| 14 | 2026-08-13 | — | v3 | Arce + Solis | Scripts `05-install-ingress-nginx.sh` (baremetal v1.11.2 con hostPort 8080/8443), `20-deploy-apis.sh` (build+import+apply), `21-smoke-test-apis.sh` (12 checks incluyendo evidencia API-claro vs BD-cifrada). |
| 15 | 2026-08-13 | — | v4 | Arce + Solis | Módulo legado LAMP: Apache + PHP + MariaDB con endpoint `/legacy/inventory`, usuario read-only, vhost loopback :8081. Script `30-install-legacy.sh`. |
| 16 | 2026-08-13 | — | v4 | Arce + Solis | Threat model STRIDE completo por componente y hardening consolidado en `docs/threat-model.md` y `docs/hardening.md`. |
| 17 | 2026-08-13 | — | v4 | Arce + Solis | Script `40-rotate-key.sh` que automatiza los 5 pasos de rotación de clave: genera v2, backup, re-cifra, actualiza deployment, verifica falla con v1 y éxito con v2. |
| 18 | 2026-08-13 | — | v5 | Arce + Solis | Stack de observabilidad completo: Prometheus 2.54.1 + cAdvisor (via kubelet), Loki 3.1.1, Promtail (DaemonSet), Grafana 11.2.0 con datasources y dashboard preprovisionados. |
| 19 | 2026-08-13 | — | v5 | Arce + Solis | Script `51-load-test.sh` con 2 perfiles (baja y alta mixto paralelo) y CronJob `pg-backup` a las 03:00 dentro del cluster. |
| 20 | 2026-08-13 | — | v6 | Arce + Solis | Panel Admin PWA (HTML/CSS/JS vanilla) con Productos, Pedidos, Clientes (identidad en claro), Legado (comparación) y About con la frase antifraude. Script `60-deploy-frontend.sh`. |
| 21 | 2026-08-13 | — | v6 | Arce + Solis | Diagramas Mermaid (lógico + despliegue), Runbook operacional de 10 secciones, SLA interno (4 SLOs) y comparativa on-prem/IaaS/PaaS/Híbrido con conclusión bifásica. |
| 22 | 2026-08-13 | — | v6 | Arce + Solis | Guía de entrega (`docs/entrega.md`): apagado limpio, compactado de VDI, export OVA, hash SHA-256, guion de video ≤3min, empaquetado final y comandos git para cierre. |

---

## Tiempo real acumulado

| Sección | Estimado | Real | Notas |
|---------|----------|------|-------|
| v1 — Infraestructura | 90 min | _pendiente_ | |
| v2 — Datos | 60 min | | |
| v3 — Servicios | 120 min | | |
| v4 — Seguridad | 90 min | | |
| v5 — Observabilidad | 90 min | | |
| v6 — Docs | 60 min | | |

---

## Commits clave

*(Se irá llenando con `git log --oneline` de cada tag).*
