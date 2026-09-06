# kunfig - Windows dispatcher. Two ways to run the stack on Windows:
#
#   native  everything runs directly on Windows: Herdr (Windows GA since
#           v0.8.2), Pi, Treehouse, No Mistakes, the AXI tools, FirstMate
#           under Git Bash. No WSL. One command, no restart.
#
#   wsl     the stack runs inside WSL Ubuntu; Windows hosts WezTerm and the
#           font. Two commands (this one, then one inside Ubuntu). The
#           conservative choice: everything runs on its officially supported
#           platform.
#
#   Set-ExecutionPolicy -Scope Process Bypass
#   .\install.ps1                 # asks which mode
#   .\install.ps1 -Mode native
#   .\install.ps1 -Mode wsl
#
# Safe to re-run in either mode.

param(
    [ValidateSet("native", "wsl")]
    [string]$Mode
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "install\host-common.ps1")

Write-Host @"

  kunfig
  Kun's agentic engineering setup, on Windows

"@ -ForegroundColor Magenta

if (-not $Mode) {
    Write-Host "How do you want to run the stack?"
    Write-Host ""
    Write-Host "  [1] Native Windows (recommended) - no WSL, one command, done"
    Write-Host "  [2] WSL Ubuntu - the stack runs on Linux inside WSL"
    Write-Host ""
    $choice = Read-Host "Choose 1 or 2"
    $Mode = if ($choice -eq "2") { "wsl" } else { "native" }
}

# ---------------------------------------------------------------------------
if ($Mode -eq "native") {
    & (Join-Path $PSScriptRoot "install\windows.ps1")
    exit $LASTEXITCODE
}

# ---------------------------------------------------------------------------
# WSL mode: this half prepares the Windows host, then hands off to Ubuntu.
# ---------------------------------------------------------------------------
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
  3. $PSCommandPath -Mode wsl
"@
}
if (-not $isAdmin) { Warn "Not elevated. WSL is already installed, so continuing." }

$NeedsRestart = $false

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

Install-WezTerm
Install-HackNerdFont
Install-WezTermConfig -Mode wsl

# ---------------------------------------------------------------------------
$wslPath = "/mnt/" + $PSScriptRoot.Substring(0,1).ToLower() + `
           $PSScriptRoot.Substring(2).Replace("\", "/")

Write-Host "`n  Windows half done.`n" -ForegroundColor Green

if ($NeedsRestart) {
    Write-Host "  RESTART NOW." -ForegroundColor Yellow
    Write-Host "  Then open Ubuntu once and create your Linux username and password.`n"
}

Write-Host "  Then open Ubuntu and run this one line:`n"
Write-Host "    bash '$wslPath/install/wsl.sh'`n" -ForegroundColor Cyan
