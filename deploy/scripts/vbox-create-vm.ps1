# vbox-create-vm.ps1 — Crea la VM del examen en VirtualBox.
# Ejecutar desde Windows (PowerShell). Idempotente: si la VM existe, reporta y sale.
#
# Uso:
#   powershell -ExecutionPolicy Bypass -File deploy\scripts\vbox-create-vm.ps1 `
#     -IsoPath "C:\ruta\a\ubuntu-26.04-live-server-amd64.iso"
#
# Opcionales:
#   -VmName        Nombre de la VM (default: cafe-boreal-vm)
#   -CpuCount      vCPUs (default: 4)
#   -RamMB         RAM MB (default: 12288)
#   -DiskGB        Disco GB (default: 80)
#   -VmFolder      Carpeta de VMs (default: la default de VirtualBox)
#   -SshHostPort   Puerto del host para SSH (default: 2222 → 22)
#   -HttpHostPort  Puerto del host para HTTP (default: 8080 → 80)
#   -HttpsHostPort Puerto del host para HTTPS (default: 8443 → 443)
#   -Start         Arranca la VM tras crearla

param(
    [Parameter(Mandatory=$true)][string]$IsoPath,
    [string]$VmName = "cafe-boreal-vm",
    [int]$CpuCount = 4,
    [int]$RamMB    = 12288,
    [int]$DiskGB   = 80,
    [string]$VmFolder = "",
    [int]$SshHostPort   = 2222,
    [int]$HttpHostPort  = 8080,
    [int]$HttpsHostPort = 8443,
    [switch]$Start
)

$ErrorActionPreference = "Stop"
$VBox = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"

if (-not (Test-Path $VBox)) { throw "VBoxManage no encontrado en $VBox" }
if (-not (Test-Path $IsoPath)) { throw "ISO no encontrada: $IsoPath" }

# Idempotencia: si la VM ya existe, no la re-crea
$existing = & $VBox list vms
if ($existing -match [regex]::Escape("`"$VmName`"")) {
    Write-Host "[vbox] La VM '$VmName' ya existe. No se re-crea." -ForegroundColor Yellow
    & $VBox showvminfo $VmName --machinereadable | Select-String "^(VMState|memory|cpus|storagecontrollername)="
    exit 0
}

Write-Host "[vbox] Creando VM $VmName ..." -ForegroundColor Cyan
$createArgs = @("createvm", "--name", $VmName, "--ostype", "Ubuntu_64", "--register")
if ($VmFolder -ne "") { $createArgs += @("--basefolder", $VmFolder) }
& $VBox @createArgs

Write-Host "[vbox] Config CPU/RAM/red/features ..." -ForegroundColor Cyan
& $VBox modifyvm $VmName `
    --cpus $CpuCount `
    --memory $RamMB `
    --vram 16 `
    --graphicscontroller vmsvga `
    --firmware efi `
    --chipset ich9 `
    --ioapic on `
    --pae on `
    --hpet on `
    --usbohci on `
    --audio-driver none `
    --clipboard-mode bidirectional `
    --nic1 nat `
    --nictype1 virtio `
    --natpf1 "ssh,tcp,,${SshHostPort},,22" `
    --natpf1 "http,tcp,,${HttpHostPort},,80" `
    --natpf1 "https,tcp,,${HttpsHostPort},,443"

# Ubica el .vbox recién creado para saber dónde poner el disco
$info = & $VBox showvminfo $VmName --machinereadable
$cfgFile = ($info | Select-String -Pattern '^CfgFile="(.+)"$').Matches.Groups[1].Value
$vmDir = Split-Path $cfgFile -Parent
$diskPath = Join-Path $vmDir "$VmName.vdi"

Write-Host "[vbox] Creando disco $DiskGB GB (VDI dinámico) en $diskPath ..." -ForegroundColor Cyan
$diskBytes = [int64]$DiskGB * 1024 * 1024 * 1024
& $VBox createmedium disk --filename $diskPath --size ($DiskGB * 1024) --format VDI --variant Standard

Write-Host "[vbox] Adjuntando controlador SATA + disco ..." -ForegroundColor Cyan
& $VBox storagectl $VmName --name "SATA" --add sata --controller IntelAhci --portcount 2 --bootable on
& $VBox storageattach $VmName --storagectl "SATA" --port 0 --device 0 --type hdd --medium $diskPath

Write-Host "[vbox] Adjuntando controlador IDE + ISO de Ubuntu ..." -ForegroundColor Cyan
& $VBox storagectl $VmName --name "IDE" --add ide --controller PIIX4
& $VBox storageattach $VmName --storagectl "IDE" --port 0 --device 0 --type dvddrive --medium $IsoPath

Write-Host "[vbox] Orden de arranque: DVD → HDD ..." -ForegroundColor Cyan
& $VBox modifyvm $VmName --boot1 dvd --boot2 disk --boot3 none --boot4 none

Write-Host "[vbox] VM lista." -ForegroundColor Green
Write-Host ""
Write-Host "Port-forwards NAT (desde Windows):" -ForegroundColor Cyan
Write-Host "  SSH   → ssh -p $SshHostPort   <usuario>@127.0.0.1"
Write-Host "  HTTP  → http://127.0.0.1:$HttpHostPort"
Write-Host "  HTTPS → https://127.0.0.1:$HttpsHostPort"
Write-Host ""

if ($Start) {
    Write-Host "[vbox] Arrancando VM en modo GUI ..." -ForegroundColor Cyan
    & $VBox startvm $VmName --type gui
} else {
    Write-Host "Para arrancar la VM: & '$VBox' startvm $VmName --type gui" -ForegroundColor Yellow
}
