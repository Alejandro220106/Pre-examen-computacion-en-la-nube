# Instalación de Ubuntu Server 26.04 LTS en la VM

Guía paso a paso del instalador **Subiquity** (el TUI que trae Ubuntu Server). Pensada para dejar la VM lista para correr los scripts de `deploy/scripts/`.

---

## 0. Crear la VM (desde Windows)

Antes de tocar el instalador, la VM debe existir. Corre el script:

```powershell
powershell -ExecutionPolicy Bypass -File deploy\scripts\vbox-create-vm.ps1 `
  -IsoPath "C:\Users\Josè Andrès\Documents\Computación en la Nube, II-26, SC-01\ISO\ubuntu-26.04-live-server-amd64.iso" `
  -Start
```

Configura: 4 vCPU, 12 GB RAM, disco 80 GB VDI, NAT con port-forwards SSH `2222→22`, HTTP `8080→80`, HTTPS `8443→443`, ISO montada, boot DVD→HDD.

---

## 1. Pantalla de bienvenida

- **Language:** English (o Español; el instalador se cae menos en inglés).
- **Update to the new installer:** *Continue without updating* (más rápido).
- **Keyboard configuration:** Layout `Spanish`, Variant `Spanish (Latin American)`. Si tenés dudas, `Identify keyboard` y presioná las teclas que pide.

## 2. Choose type of install

- **Ubuntu Server** (no minimized). Necesitamos las herramientas base.

## 3. Network connections

- Debería aparecer `enp0s3` con DHCP en `10.0.2.x` (la NAT de VirtualBox). Aceptar tal cual.

## 4. Proxy address

- Dejar en blanco.

## 5. Ubuntu archive mirror

- Aceptar el default (`http://cr.archive.ubuntu.com/ubuntu` o similar).

## 6. Storage configuration

- **Use an entire disk** → `/dev/sda` (los 80 GB).
- **Set up this disk as an LVM group:** ✅ *marcado* (el default).
- **Encrypt the LVM group with LUKS:** ❌ *desmarcado* (no lo necesitamos y complica el arranque).
- Confirmar y continuar. En "Confirm destructive action" → *Continue*.

## 7. Profile setup

| Campo | Valor |
|---|---|
| Your name | `Cafe Boreal` |
| Your server's name | `cafeboreal` |
| Username | `cafeboreal` |
| Password | *(el que quieras — anotalo)* |

## 8. Upgrade to Ubuntu Pro

- **Skip for now**.

## 9. SSH Setup

- ✅ **Install OpenSSH server** (imprescindible para trabajar cómodo desde Windows).
- Import SSH key: **No**.

## 10. Featured Server Snaps

- **NO seleccionar ninguno**. Docker, k3s, etc. los instalamos por script (mejor control de versiones).
- *Done*.

## 11. Instalación

Tarda 5–10 minutos. Cuando termine → **Reboot Now**. Si pide "please remove installation medium", el script ya desmontó la ISO virtualmente; presioná *Enter*.

## 12. Primer login

Login con `cafeboreal` / *tu password*. Verificá:

```bash
ip a                            # esperar enp0s3 con 10.0.2.15/24
sudo systemctl status ssh       # active (running)
```

## 13. Conectarse desde Windows (opcional pero muy recomendado)

Desde PowerShell del host:

```powershell
ssh -p 2222 cafeboreal@127.0.0.1
```

A partir de aquí trabajás en la sesión SSH, mucho más cómoda que la consola de VirtualBox (copy-paste funciona).

## 14. Clonar el repo dentro de la VM

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/Alejandro220106/Pre-examen-computacion-en-la-nube.git
cd Pre-examen-computacion-en-la-nube
git checkout exam    # o main, según haya quedado el push inicial
```

## 15. Correr Sección 1

```bash
sudo bash deploy/scripts/00-prep-vm.sh
sudo bash deploy/scripts/01-install-docker-k3s.sh
# ⚠️ tras el 01, hacer log-out/log-in para tomar el grupo 'docker'
sudo bash deploy/scripts/02-tls-certs.sh
sudo bash deploy/scripts/03-nginx.sh
bash deploy/scripts/04-postgres.sh
bash deploy/scripts/99-smoke-test.sh
```

Si el smoke test da `15 OK / 0 FAIL`, capturá evidencias (ver `docs/plan-seccion-1.md`) y crea el tag `v1-Infraestructura`.

---

## Troubleshooting

| Síntoma | Causa probable | Fix |
|---|---|---|
| VM no arranca de la ISO | Boot order mal | `VBoxManage modifyvm cafe-boreal-vm --boot1 dvd --boot2 disk` |
| Instalador congelado en "Configuring cloud-init" | Espera normal | Dejar 5-10 min más |
| SSH da "Connection refused" | Servicio ssh no arrancó | En la VM: `sudo systemctl enable --now ssh` |
| Puerto 2222 no responde desde Windows | Port forward no aplicado | En Windows: `VBoxManage showvminfo cafe-boreal-vm \| findstr Forwarding` |
| k3s falla con "cgroup v1" | Kernel viejo | Ubuntu 26.04 usa cgroup v2 por default. Si ves esto, chequear `mount \| grep cgroup2` |
| Sin internet en la VM | NAT roto | `sudo systemctl restart systemd-networkd` |
