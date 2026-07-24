# kunfig - the Windows half. Run from an ELEVATED PowerShell.
#
#   Set-ExecutionPolicy -Scope Process Bypass
#   .\install.ps1
#
# Installs WSL Ubuntu, WezTerm, and Hack Nerd Font, then hands you the one
# command to run inside WSL. Safe to re-run.

$ErrorActionPreference = "Stop"

function Step($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Warn($m) { Write-Host "    warning: $m" -ForegroundColor Yellow }
function Die($m)  { Write-Host "`nERROR: $m`n" -ForegroundColor Red; exit 1 }

Write-Host @"

  kunfig
  Kun's agentic engineering setup, on Windows + WSL

"@ -ForegroundColor Magenta

$isAdmin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
  ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# Only installing WSL genuinely needs elevation. If WSL is already here, the
# rest runs fine as a normal user.
wsl --status *> $null
$wslPresent = ($LASTEXITCODE -eq 0)

if (-not $isAdmin -and -not $wslPresent) {
    Die @"
WSL is not installed yet, so this needs Administrator.

  1. Right-click PowerShell -> Run as administrator
  2. Set-ExecutionPolicy -Scope Process Bypass
  3. $PSCommandPath
"@
}
if (-not $isAdmin) { Warn "Not elevated. WSL is already installed, so continuing." }

$NeedsRestart = $false

# --------------------------------------------------------------------------
Step "WSL Ubuntu"
if (-not $wslPresent) {
    Write-Host "    installing WSL with Ubuntu (this needs a restart)"
    wsl --install -d Ubuntu
    $NeedsRestart = $true
} else {
    $distros = (wsl --list --quiet) -join " "
    if ($distros -notmatch "Ubuntu") {
        Write-Host "    installing the Ubuntu distro"
        wsl --install -d Ubuntu
    } else {
        Write-Host "    already installed"
    }
}

# --------------------------------------------------------------------------
Step "WezTerm"
if (Get-Command wezterm -ErrorAction SilentlyContinue) {
    Write-Host "    already installed"
} else {
    winget install --id wez.wezterm -e --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { Warn "winget failed. Install from https://wezterm.org and re-run." }
}

# --------------------------------------------------------------------------
Step "Hack Nerd Font"
# The WezTerm config asks for this font by name. Without it you get fallback
# glyphs and broken box-drawing in herdr, lazygit, and starship.
$fontDir = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts"

if (Get-ChildItem $fontDir -Filter "HackNerdFont*.ttf" -ErrorAction SilentlyContinue) {
    Write-Host "    already installed"
} else {
    $tmp = Join-Path $env:TEMP "kunfig-font"
    New-Item -ItemType Directory -Force $tmp | Out-Null
    $zip = Join-Path $tmp "Hack.zip"

    Write-Host "    downloading from ryanoasis/nerd-fonts"
    Invoke-WebRequest -UseBasicParsing `
        -Uri "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.zip" `
        -OutFile $zip
    Expand-Archive $zip -DestinationPath $tmp -Force
    New-Item -ItemType Directory -Force $fontDir | Out-Null

    # Per-user install: copy the file, then register the name. No admin needed
    # and it leaves the system font store alone.
    $regKey = "HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts"
    $count = 0
    Get-ChildItem $tmp -Filter "*.ttf" | ForEach-Object {
        $dest = Join-Path $fontDir $_.Name
        Copy-Item $_.FullName $dest -Force
        New-ItemProperty -Path $regKey -Name "$($_.BaseName) (TrueType)" `
            -Value $dest -PropertyType String -Force | Out-Null
        $count++
    }
    Remove-Item $tmp -Recurse -Force

    # Copying the file and writing the registry key is NOT enough: GDI and
    # DirectWrite do not rescan on their own, so apps report the font as
    # missing until the next sign-in. Register it now and tell running apps.
    # SendMessageTimeout, not SendMessage - an untimed broadcast blocks on any
    # unresponsive window on the desktop.
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class KunfigFont {
  [DllImport("gdi32.dll", CharSet=CharSet.Unicode)]
  public static extern int AddFontResourceW(string path);
  [DllImport("user32.dll", CharSet=CharSet.Auto)]
  public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, IntPtr wParam,
      IntPtr lParam, uint flags, uint timeout, out IntPtr result);
}
'@
    Get-ChildItem $fontDir -Filter "HackNerdFont*.ttf" | ForEach-Object {
        [KunfigFont]::AddFontResourceW($_.FullName) | Out-Null
    }
    $r = [IntPtr]::Zero
    # HWND_BROADCAST 0xffff, WM_FONTCHANGE 0x1D, SMTO_ABORTIFHUNG 0x2, 5s
    [KunfigFont]::SendMessageTimeout([IntPtr]0xffff, 0x1D, [IntPtr]::Zero,
        [IntPtr]::Zero, 0x2, 5000, [ref]$r) | Out-Null
    Write-Host "    installed $count font files"
}

# --------------------------------------------------------------------------
Step "WezTerm config"
$source = Join-Path $PSScriptRoot "windows\.wezterm.lua"
$target = Join-Path $env:USERPROFILE ".wezterm.lua"
if (Test-Path $target) {
    Copy-Item $target "$target.backup.$(Get-Date -Format yyyyMMddHHmmss)" -Force
    Write-Host "    backed up your existing config"
}
Copy-Item $source $target -Force
Write-Host "    wrote $target"

# --------------------------------------------------------------------------
$wslPath = "/mnt/" + $PSScriptRoot.Substring(0,1).ToLower() + `
           $PSScriptRoot.Substring(2).Replace("\", "/")

Write-Host "`n  Windows half done.`n" -ForegroundColor Green

if ($NeedsRestart) {
    Write-Host "  RESTART NOW." -ForegroundColor Yellow
    Write-Host "  Then open Ubuntu once and create your Linux username and password.`n"
}

Write-Host "  Then open Ubuntu and run this one line:`n"
Write-Host "    bash '$wslPath/install.sh'`n" -ForegroundColor Cyan
