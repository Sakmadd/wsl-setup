# ============================================================
#  WSL Development Setup - Windows (Script 1 of 2)
#  Jalankan di PowerShell sebagai Administrator
# ============================================================

function Write-Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Write-OK($msg)   { Write-Host "    [OK] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "    [!]  $msg" -ForegroundColor Yellow }

Write-Host @"

  ██╗    ██╗███████╗██╗      ███████╗███████╗████████╗██╗   ██╗██████╗ 
  ██║    ██║██╔════╝██║      ██╔════╝██╔════╝╚══██╔══╝██║   ██║██╔══██╗
  ██║ █╗ ██║███████╗██║      ███████╗█████╗     ██║   ██║   ██║██████╔╝
  ██║███╗██║╚════██║██║      ╚════██║██╔══╝     ██║   ██║   ██║██╔═══╝ 
  ╚███╔███╔╝███████║███████╗ ███████║███████╗   ██║   ╚██████╔╝██║     
   ╚══╝╚══╝ ╚══════╝╚══════╝ ╚══════╝╚══════╝   ╚═╝    ╚═════╝ ╚═╝     

  Dev Environment Setup — Step 1: Windows
"@ -ForegroundColor Magenta

# ── Cek Admin ───────────────────────────────────────────────
if (-not ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "`n[ERROR] Jalankan PowerShell sebagai Administrator!" -ForegroundColor Red
    exit 1
}

# ── 1. Enable WSL & Virtual Machine Platform ────────────────
Write-Step "Mengaktifkan WSL dan Virtual Machine Platform..."
$wslFeature = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux
$vmFeature   = Get-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform

if ($wslFeature.State -ne "Enabled") {
    Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux -NoRestart | Out-Null
    Write-OK "WSL diaktifkan"
} else { Write-OK "WSL sudah aktif" }

if ($vmFeature.State -ne "Enabled") {
    Enable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform -NoRestart | Out-Null
    Write-OK "Virtual Machine Platform diaktifkan"
} else { Write-OK "Virtual Machine Platform sudah aktif" }

# ── 2. Set WSL default version ke 2 ─────────────────────────
Write-Step "Set WSL default ke versi 2..."
wsl --set-default-version 2 | Out-Null
Write-OK "WSL2 set sebagai default"

# ── 3. Install Ubuntu ────────────────────────────────────────
Write-Step "Mengecek instalasi Ubuntu..."
$distros = wsl --list --quiet 2>$null
if ($distros -match "Ubuntu") {
    Write-OK "Ubuntu sudah terinstall"
} else {
    Write-Host "    Menginstall Ubuntu (proses ini memerlukan koneksi internet)..." -ForegroundColor Yellow
    wsl --install -d Ubuntu
    Write-OK "Ubuntu berhasil diinstall"
}

# ── 4. Install Windows Terminal via winget ───────────────────
Write-Step "Mengecek Windows Terminal..."
$wtInstalled = winget list --id Microsoft.WindowsTerminal 2>$null | Select-String "Microsoft.WindowsTerminal"
if ($wtInstalled) {
    Write-OK "Windows Terminal sudah terinstall"
} else {
    Write-Host "    Menginstall Windows Terminal..." -ForegroundColor Yellow
    winget install --id Microsoft.WindowsTerminal -e --silent
    Write-OK "Windows Terminal terinstall"
}

# ── 5. Konfigurasi Windows Terminal ─────────────────────────
Write-Step "Mengkonfigurasi Windows Terminal..."
$wtSettingsPath = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"

if (Test-Path $wtSettingsPath) {
    $settings = Get-Content $wtSettingsPath | ConvertFrom-Json

    # Cari GUID Ubuntu
    $ubuntuProfile = $settings.profiles.list | Where-Object { $_.name -eq "Ubuntu" }
    if ($ubuntuProfile) {
        $settings.defaultProfile = $ubuntuProfile.guid
        $ubuntuProfile | Add-Member -NotePropertyName "startingDirectory" -NotePropertyValue "~" -Force
        $ubuntuProfile | Add-Member -NotePropertyName "colorScheme" -NotePropertyValue "Ubuntu" -Force

        $fontObj = [PSCustomObject]@{ face = "CaskaydiaCove NF"; size = 13 }
        $ubuntuProfile | Add-Member -NotePropertyName "font" -NotePropertyValue $fontObj -Force

        $settings | ConvertTo-Json -Depth 10 | Set-Content $wtSettingsPath
        Write-OK "Windows Terminal dikonfigurasi dengan Ubuntu sebagai default"
    } else {
        Write-Warn "Profile Ubuntu belum ditemukan. Jalankan ulang script ini setelah Ubuntu selesai diinstall."
    }
} else {
    Write-Warn "Settings Windows Terminal belum ditemukan. Buka Windows Terminal sekali lalu jalankan ulang script ini."
}

# ── 6. Shortcut Ctrl+Alt+T ──────────────────────────────────
Write-Step "Membuat shortcut Ctrl+Alt+T untuk Windows Terminal..."

$wtExePath = (Get-Command wt.exe -ErrorAction SilentlyContinue)?.Source
if (-not $wtExePath) {
    # Cari manual di lokasi umum
    $wtExePath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\wt.exe"
}

if (Test-Path $wtExePath) {
    $shortcutPath = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Windows Terminal.lnk"
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $wtExePath
    $shortcut.Hotkey = "Ctrl+Alt+T"
    $shortcut.WindowStyle = 1
    $shortcut.Save()
    Write-OK "Shortcut Ctrl+Alt+T berhasil dibuat"
} else {
    # Fallback: buat shortcut di Desktop dulu
    $shortcutPath = "$env:USERPROFILE\Desktop\Windows Terminal.lnk"
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = "wt.exe"
    $shortcut.Hotkey = "Ctrl+Alt+T"
    $shortcut.WindowStyle = 1
    $shortcut.Save()
    Write-OK "Shortcut Ctrl+Alt+T dibuat di Desktop"
    Write-Warn "Jika shortcut tidak berfungsi, pin Windows Terminal ke Start Menu lalu set hotkey manual."
}

# ── Selesai ──────────────────────────────────────────────────
Write-Host @"

  ✅ Step 1 selesai!

  Langkah selanjutnya:
  1. RESTART PC kamu sekarang
  2. Setelah restart, Ubuntu akan meminta username & password — isi sesuai preferensi
  3. Setelah masuk Ubuntu, jalankan script kedua:

     curl -fsSL https://raw.githubusercontent.com/YOUR_REPO/setup/main/2_ubuntu_setup.sh | bash
     
     (atau copy file 2_ubuntu_setup.sh ke Ubuntu lalu jalankan: bash 2_ubuntu_setup.sh)

"@ -ForegroundColor Green

$restart = Read-Host "Restart sekarang? (y/n)"
if ($restart -eq "y") { Restart-Computer }