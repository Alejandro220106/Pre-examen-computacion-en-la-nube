# Plan — Sección 1: Infraestructura base

**Tag objetivo:** `v1-Infraestructura`
**Duración estimada:** 60–90 min de trabajo activo dentro de la VM.

---

## Objetivo

Dejar la VM Ubuntu 26.04 LTS con: usuarios y firewall configurados, Docker + k3s corriendo, un contenedor PostgreSQL persistente y Nginx con TLS autofirmado sirviendo HTTPS en `localhost`. Todo reproducible desde cero con los scripts de `deploy/scripts/`.

> Nota: el enunciado sugería Ubuntu 22.04 pero usamos **26.04 LTS** (última LTS disponible al 2026-08-13, salió en abril). Los scripts funcionan sin cambios en ambas.

---

## Decisiones ya tomadas

| # | Decisión | Motivo |
|---|----------|--------|
| 1 | Orquestador **k3s** en vez de minikube | Menos RAM (~500 MB vs ~1.5 GB), arranca en segundos, incluye Traefik + servicelb sin addons. Deja recursos para Postgres, Prometheus, Grafana, Loki y XAMPP en la misma VM de 12 GB. |
| 2 | **PostgreSQL 16** oficial (imagen `postgres:16-alpine`) | Liviano, extensión `pgcrypto` disponible sin build custom. Cifrado con `pgp_sym_encrypt` cubre requisito de sección 4. |
| 3 | Postgres como **Deployment + PVC** dentro de K8s (no docker-compose aparte) | Cumple criterio "BD desplegada en contenedor" y ya empieza a poblar el cluster que se evalúa. |
| 4 | Nginx **fuera** del cluster, en el host de la VM | Permite terminar TLS antes de entrar a Traefik/Ingress y evita doble certificado. `/api/*` va al Ingress (`127.0.0.1:80`), `/legacy/*` al Apache de XAMPP. |
| 5 | CA local propia + cert `localhost` | Requisito literal "TLS autofirmado". Se distribuye el crt de la CA para poder importarlo en el navegador si se quiere quitar el warning. |
| 6 | UFW en modo estricto: solo 22/80/443 | Hardening exigido en sección 4, pero cuesta 30 s activarlo ya. |

---

## Checklist (evaluable)

- [ ] VM Ubuntu 26.04 LTS creada e importable (OVA — usamos VirtualBox).
- [ ] Recursos: 4 vCPU, 12 GB RAM, 80 GB disco. Red NAT con port-forward o bridged.
- [ ] Usuario no-root con `sudo`; deshabilitar login SSH del root.
- [ ] UFW activo: `ufw status` → allow 22/80/443.
- [ ] Docker instalado, servicio `enabled`.
- [ ] k3s instalado, `kubectl get nodes` → Ready.
- [ ] `kubectl` accesible sin sudo (`~/.kube/config` con permisos del usuario).
- [ ] Namespace `cafeboreal` creado.
- [ ] Postgres desplegado con PVC persistente (test: borrar pod, dato sigue ahí).
- [ ] Certificado CA + servidor generados en `deploy/nginx/certs/` (fuera de git).
- [ ] Nginx sirviendo `https://localhost/` con landing HTML.
- [ ] Redirect `http://localhost/` → `https://localhost/` funcional.
- [ ] Frase antifraude visible como comentario en `nginx.conf`.
- [ ] Repo con ramas `main` y `exam`; permisos al profesor.
- [ ] Tag anotado `v1-Infraestructura` creado y pusheado.
- [ ] Entrada correspondiente en `CHANGELOG.md`.

---

## Orden de ejecución

```bash
# Dentro de la VM, como usuario con sudo:
git clone https://github.com/Alejandro220106/Pre-examen-computacion-en-la-nube.git
cd Pre-examen-computacion-en-la-nube
git checkout exam

sudo bash deploy/scripts/00-prep-vm.sh          # ~1 min
sudo bash deploy/scripts/01-install-docker-k3s.sh  # ~3 min
sudo bash deploy/scripts/02-tls-certs.sh        # <10 s
sudo bash deploy/scripts/03-nginx.sh            # ~1 min
bash deploy/scripts/04-postgres.sh              # ~2 min (image pull)
bash deploy/scripts/99-smoke-test.sh            # <30 s
```

---

## Evidencias a capturar (guardar en `evidence/seccion-1/`)

| Archivo | Cómo generarlo |
|---------|----------------|
| `01-ufw-status.png` | `sudo ufw status verbose` |
| `02-docker-version.png` | `docker --version && docker info` |
| `03-kubectl-nodes.png` | `kubectl get nodes -o wide` |
| `04-postgres-pod.png` | `kubectl -n cafeboreal get pod,pvc,svc` |
| `05-postgres-persistencia.png` | Crear tabla → borrar pod → esperar respawn → ver que tabla sigue |
| `06-nginx-https.png` | `curl -kIv https://localhost/ 2>&1 \| head -30` |
| `07-nginx-redirect.png` | `curl -Iv http://localhost/ 2>&1 \| head -10` (esperar 301) |
| `08-cert-info.png` | `openssl s_client -connect localhost:443 -servername localhost </dev/null 2>/dev/null \| openssl x509 -noout -subject -issuer -dates` |
| `09-git-tag.png` | `git tag -n v1-Infraestructura` en el repo del profesor |

---

## Verificación de aceptación (criterios del examen aplicables a esta sección)

- ✅ `kubectl get nodes,pods -A` sin `CrashLoopBackOff`.
- ✅ HTTPS operativo con certificado autofirmado.
- ✅ Redirección HTTP → HTTPS.
- ✅ Repositorio público con ramas y tag `v1-Infraestructura`.

Los demás criterios (endpoints `/api/*`, cifrado de identidad, observabilidad, backups) corresponden a secciones posteriores.

---

## Riesgos y mitigaciones

| Riesgo | Mitigación |
|--------|------------|
| k3s conflicto con `docker` en cgroups v1 | Ubuntu 22.04 usa cgroups v2 por default; si falla, script `01` verifica y aborta con mensaje claro. |
| Nginx del host colisiona con Traefik del cluster | Traefik queda en `--service-lb` mapeando a `:80/:443` del nodo. Se **deshabilita** Traefik en k3s (`--disable traefik`) y se usa el Ingress `nginx-ingress` en `:8080/:8443` interno; el Nginx del host termina TLS y reverse-proxea. Script `01` incluye el flag. |
| Certificado autofirmado da warning en el navegador | Documentado en runbook; para el video se importa la CA local. |
| Perder el `~/.kube/config` al reinstalar k3s | Script `01` es idempotente: si detecta k3s ya instalado, no reinstala, solo re-emite kubeconfig. |
