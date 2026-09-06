# kunfig - shared Windows host steps, dot-sourced by install.ps1 (WSL mode)
# and install\windows.ps1 (native mode). Everything here is per-user and
# idempotent; nothing needs Administrator.

function Step($m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Warn($m) { Write-Host "    warning: $m" -ForegroundColor Yellow }
function Die($m)  { Write-Host "`nERROR: $m`n" -ForegroundColor Red; exit 1 }

function Install-WezTerm {
    Step "WezTerm"
    if (Get-Command wezterm -ErrorAction SilentlyContinue) {
        Write-Host "    already installed"
    } else {
        winget install --id wez.wezterm -e --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0) { Warn "winget failed. Install from https://wezterm.org and re-run." }
    }
}

function Install-HackNerdFont {
    Step "Hack Nerd Font"
    # The WezTerm config asks for this font by name. Without it you get fallback
    # glyphs and broken box-drawing in herdr, lazygit, and starship.
    $fontDir = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts"

    if (Get-ChildItem $fontDir -Filter "HackNerdFont*.ttf" -ErrorAction SilentlyContinue) {
        Write-Host "    already installed"
        return
    }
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

function Install-WezTermConfig {
    param([ValidateSet("native", "wsl")][string]$Mode)
    Step "WezTerm config ($Mode)"
    $source = Join-Path (Split-Path $PSScriptRoot -Parent) "windows\.wezterm.lua"
    $target = Join-Path $env:USERPROFILE ".wezterm.lua"
    $content = Get-Content $source -Raw
    if ($Mode -eq "wsl") {
        # The repo copy defaults to the native shell; WSL mode opens the distro.
        $content = $content -replace 'config\.default_prog = \{ "pwsh\.exe", "-NoLogo" \}',
            'config.default_domain = "WSL:Ubuntu"'
    }
    if (Test-Path $target) {
        Copy-Item $target "$target.backup.$(Get-Date -Format yyyyMMddHHmmss)" -Force
        Write-Host "    backed up your existing config"
    }
    Set-Content -Path $target -Value $content -Encoding utf8 -NoNewline
    Write-Host "    wrote $target"
}
