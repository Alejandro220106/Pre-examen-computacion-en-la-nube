# Guía de entrega — Café Boreal

Checklist final para empaquetar el examen antes de subir el enlace al profesor.

---

## 1. Estado antes de exportar la VM

Correr dentro de la VM:

```bash
# 1. Actualizar código a último HEAD
cd ~/Pre-examen-computacion-en-la-nube
git pull

# 2. Sanity check: los dos smoke tests en verde
bash deploy/scripts/99-smoke-test.sh          # 15/15
bash deploy/scripts/21-smoke-test-apis.sh     # 12/12

# 3. Dump final
bash deploy/backup/backup.sh --keep 10

# 4. Escalado a 0 (para dump consistente y VM más chica)
kubectl -n cafeboreal scale deploy --all --replicas=0
kubectl -n monitoring scale deploy --all --replicas=0
sudo systemctl poweroff
```

---

## 2. Compactar el disco de la VM (opcional pero recomendado)

En Windows, con la VM apagada:

```powershell
$vdi = "$env:USERPROFILE\VirtualBox VMs\cafe-boreal-vm\cafe-boreal-vm.vdi"
& "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" modifymedium disk $vdi --compact
```

Antes de esto, dentro de la VM: `sudo apt-get clean && sudo journalctl --vacuum-time=1d && sudo cat /dev/zero > /zero.fill; sudo rm /zero.fill` (llena espacio libre con ceros para que `--compact` funcione).

---

## 3. Exportar OVA (formato universal — VirtualBox, VMware, etc.)

```powershell
$vbox = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
$out  = "$env:USERPROFILE\Desktop\cafe-boreal-vm.ova"
& $vbox export "cafe-boreal-vm" `
    --output $out `
    --ovf20 `
    --manifest `
    --options manifest,iso,nomacs `
    --vsys 0 `
    --product "Café Boreal ITI-522" `
    --producturl "https://github.com/Alejandro220106/Pre-examen-computacion-en-la-nube" `
    --vendor "Arce & Solis" `
    --version "1.0"
```

Alternativa: exportar VDI/VHDX directamente (para Hyper-V).

---

## 4. Hash SHA-256 del entregable

```powershell
Get-FileHash "$env:USERPROFILE\Desktop\cafe-boreal-vm.ova" -Algorithm SHA256 |
  Select-Object Hash, Path |
  Out-File "$env:USERPROFILE\Desktop\cafe-boreal-vm.ova.sha256.txt" -Encoding utf8
Get-Content "$env:USERPROFILE\Desktop\cafe-boreal-vm.ova.sha256.txt"
```

Verificación (desde otro equipo tras copiar el OVA):

```powershell
(Get-FileHash cafe-boreal-vm.ova -Algorithm SHA256).Hash
# debe coincidir con lo que dice cafe-boreal-vm.ova.sha256.txt
```

---

## 5. Video ≤ 3 min (grabar DENTRO de la VM)

Contenido mínimo a mostrar, en orden:

1. **Bienvenida** (5 s) — decir nombres y fecha, mostrar la frase antifraude en pantalla.
2. **`kubectl get pods -A`** (10 s) — todo Running, sin CrashLoopBackOff.
3. **Panel Admin en HTTPS** (60 s):
   - Productos (listar + crear uno + editar).
   - Pedidos (crear con múltiples ítems, ver detalle, cambiar estado).
   - Clientes (mostrar identidad en claro).
   - Legado (mostrar comparación con inventario).
   - About (frase antifraude visible).
4. **Evidencia cifrado** (30 s):
   - Consola: `kubectl -n cafeboreal exec ... -- psql -c "SELECT nombre, encode(identidad_cifrada,'base64') FROM cafeboreal.customers LIMIT 2;"` → bytea.
   - Volver al panel: mismo cliente en claro.
5. **Grafana** (30 s) — dashboard "Café Boreal — Overview" con CPU/mem por pod; ir a Explore Loki y correr `{namespace="cafeboreal"}`.
6. **Prueba de carga breve** (15 s) — `ab -n 200 -c 10 https://localhost/api/catalog/healthz` mostrando el p95.

Herramientas de grabación sugeridas dentro de la VM:
- **OBS Studio** (si se instaló GUI liviana como xfce). Alternativa: capturar la ventana de VirtualBox desde el host y correr los pasos por SSH.
- **VirtualBox Screen Recording**: menú **Ver → Grabación → Iniciar** (queda en `~/.config/VirtualBox/`).

---

## 6. Estructura del entregable final

```
cafe-boreal-entrega/
├── cafe-boreal-vm.ova              # imagen exportada
├── cafe-boreal-vm.ova.sha256.txt   # hash del OVA
├── video-demo.mp4                  # ≤3 min
├── README-entrega.md               # este archivo + enlace al repo
```

## 7. Contenido del `README-entrega.md`

```markdown
# Café Boreal — Entrega examen ITI-522

**Fecha:** 2026-08-13
**Estudiantes:** Luis Alejandro Arce Araya · Jose Andrés Solis Gamboa
**Profesor:** Andrés Joseph Jimenez Leandro
**Frase única antifraude:** `Café Boreal ITI-522 — Arce & Solis — 13/08/2026`

## Repositorio
https://github.com/Alejandro220106/Pre-examen-computacion-en-la-nube
- Ramas: `main` (estable) / `exam` (trabajo)
- Tags anotados por sección: `v1-Infraestructura`, `v2-Datos`, `v3-Servicios`, `v4-Seguridad`, `v5-Observabilidad`, `v6-Docs`

## Contenido de este paquete
- `cafe-boreal-vm.ova` — VM Ubuntu 26.04 LTS lista para importar.
  - Credenciales: usuario `cafeboreal` / password documentado por separado al profesor.
  - Al arrancar: `bash ~/Pre-examen-computacion-en-la-nube/deploy/scripts/99-smoke-test.sh` debería dar 15/15.
- `cafe-boreal-vm.ova.sha256.txt` — hash SHA-256 para verificar integridad.
- `video-demo.mp4` — recorrido end-to-end de <3 min.

## Cómo importar (VirtualBox)
```
VBoxManage import cafe-boreal-vm.ova
VBoxManage startvm cafe-boreal-vm
```

## Puertos NAT (desde el host)
- SSH: `ssh -p 2222 cafeboreal@127.0.0.1`
- HTTP: `http://127.0.0.1:8080` (redirige a HTTPS)
- HTTPS: `https://127.0.0.1:8443`
```

---

## 8. Push final al repo y tag v6

Dentro del repo:

```bash
git add .
git commit -m "v6-Docs: diagramas, runbook, SLA, guía de entrega, frontend, hardening final

Co-authored-by: Jose Andres Solis Gamboa <claudealejose230106@gmail.com>"

git tag -a v6-Docs -m "Sección 6: documentación completa y guía de entrega"
git push origin exam
git push origin --tags

# Merge de exam a main como versión final
git checkout main
git merge --no-ff exam -m "merge exam → main: entrega examen ITI-522"
git push origin main
```

Cerrar `docs/bitacora.md` con las horas reales finales.
