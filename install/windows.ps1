# kunfig - native Windows install. No WSL involved.
#
#   Set-ExecutionPolicy -Scope Process Bypass
#   .\install\windows.ps1
#
# Everything is per-user: winget packages, npm globals, and the vendors' own
# Windows installers (herdr, treehouse, no-mistakes all install under
# LOCALAPPDATA and touch only the User PATH). Safe to re-run; anything it
# replaces is backed up first.
#
# Requires: winget (ships with Windows 11) and Git for Windows - FirstMate's
# harness scripts run under Git Bash, which Git for Windows provides.

# Not "Stop": npm, git, and the vendor installers write progress and warnings
# to stderr, which Windows PowerShell 5.1 wraps in NativeCommandError - under
# Stop, a harmless "npm warn deprecated" kills the whole install. Failures are
# checked explicitly (Get-Command / $LASTEXITCODE / try-catch) instead.
$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

. (Join-Path $PSScriptRoot "host-common.ps1")

$Repo     = Split-Path $PSScriptRoot -Parent
$Dotfiles = Join-Path $env:USERPROFILE ".kunfig"
$FM       = Join-Path $env:USERPROFILE "kun-agent-workspace"
$Stamp    = Get-Date -Format yyyyMMddHHmmss

function Backup-IfExists($path) {
    if (Test-Path $path) {
        Move-Item $path "$path.backup.$Stamp" -Force
        Write-Host "    backed up $(Split-Path $path -Leaf)"
    }
}

function Install-Winget($id) {
    winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements *> $null
    if ($LASTEXITCODE -notin 0, -1978335189) {  # -1978335189 = already installed
        Warn "winget install $id returned $LASTEXITCODE"
    }
}

Write-Host @"

  kunfig
  Kun's agentic engineering setup, native on Windows

"@ -ForegroundColor Magenta

# ---------------------------------------------------------------------------
Step "Preflight"
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Die "winget not found. Install 'App Installer' from the Microsoft Store, then re-run."
}
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "    installing Git for Windows (provides Git Bash, which FirstMate needs)"
    Install-Winget "Git.Git"
}
$gitBash = Join-Path $env:ProgramFiles "Git\bin\bash.exe"
if (-not (Test-Path $gitBash)) {
    $gitBash = "bash"  # fall back to PATH resolution
}
Write-Host "    git bash: $gitBash"

# ---------------------------------------------------------------------------
Step "Staging kunfig"
if ((Resolve-Path $Repo).Path -ne (Join-Path $env:USERPROFILE ".kunfig")) {
    if (Test-Path (Join-Path $Dotfiles ".git")) {
        Write-Host "    $Dotfiles already exists; keeping it as the source of truth"
    } elseif (Test-Path $Dotfiles) {
        Write-Host "    $Dotfiles already exists; keeping it as the source of truth"
    } else {
        Write-Host "    copying to $Dotfiles"
        Copy-Item $Repo $Dotfiles -Recurse -Force
    }
} else {
    Write-Host "    running from $Dotfiles"
}

# ---------------------------------------------------------------------------
Step "CLI toolchain (winget)"
# node LTS, gh, jq, ripgrep, fd, fzf, lazygit, neovim, PowerShell 7, starship,
# python (for bin/quota). Each is a no-op when already present.
# Refresh PATH from the registry first so tools installed by an earlier run
# (or earlier today) are seen even though this session predates them.
$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
            [Environment]::GetEnvironmentVariable("Path", "User")
$tools = @(
    @("node",     "OpenJS.NodeJS.LTS"),
    @("gh",       "GitHub.cli"),
    @("jq",       "jqlang.jq"),
    @("rg",       "BurntSushi.ripgrep.MSVC"),
    @("fd",       "sharkdp.fd"),
    @("fzf",      "junegunn.fzf"),
    @("lazygit",  "JesseDuffield.lazygit"),
    @("nvim",     "Neovim.Neovim"),
    @("pwsh",     "Microsoft.PowerShell"),
    @("starship", "Starship.Starship"),
    @("python",   "Python.Python.3.13")
)
foreach ($t in $tools) {
    $cmd, $id = $t
    if (Get-Command $cmd -ErrorAction SilentlyContinue) {
        Write-Host "    $cmd already installed"
    } else {
        Write-Host "    installing $id"
        Install-Winget $id
    }
}

# winget edits the User PATH in the registry; this session predates that.
# Pull the updated values in so the rest of this script can call the tools.
$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
            [Environment]::GetEnvironmentVariable("Path", "User")

Install-WezTerm
Install-HackNerdFont
Install-WezTermConfig -Mode native

# ---------------------------------------------------------------------------
Step "Agent harnesses and helper tools (npm)"
if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
    Die "npm still not found after installing Node. Open a new terminal and re-run."
}
npm install -g @earendil-works/pi-coding-agent opencode-ai gnhf `
    gh-axi chrome-devtools-axi lavish-axi tasks-axi quota-axi *> $null
foreach ($c in "pi", "opencode", "gnhf", "gh-axi", "lavish-axi", "tasks-axi", "quota-axi", "chrome-devtools-axi") {
    $shim = Join-Path $env:APPDATA "npm\$c.cmd"
    if (Test-Path $shim) { Write-Host "    $c ok" } else { Warn "$c did not install" }
}

Step "Claude Code"
if (Get-Command claude -ErrorAction SilentlyContinue) {
    Write-Host "    already installed"
} else {
    npm install -g "@anthropic-ai/claude-code" *> $null
    if (Get-Command claude -ErrorAction SilentlyContinue) { Write-Host "    installed" }
    else { Warn "claude did not install; see https://claude.com/claude-code" }
}

# ---------------------------------------------------------------------------
Step "Herdr (native Windows, stable channel)"
# Windows support went GA in herdr 0.8.2. The vendor installer is per-user:
# ~\.herdr for versioned releases, LOCALAPPDATA\Programs\Herdr\bin on PATH.
if (Get-Command herdr -ErrorAction SilentlyContinue) {
    Write-Host "    already installed: $((herdr --version) 2>$null)"
} else {
    try { Invoke-RestMethod https://herdr.dev/install.ps1 -ErrorAction Stop | Invoke-Expression }
    catch { Warn "herdr install failed: $($_.Exception.Message)" }
}

Step "Treehouse"
if (Get-Command treehouse -ErrorAction SilentlyContinue) {
    Write-Host "    already installed"
} else {
    try { Invoke-RestMethod https://kunchenguid.github.io/treehouse/install.ps1 -ErrorAction Stop | Invoke-Expression }
    catch { Warn "treehouse install failed: $($_.Exception.Message)" }
}

Step "No Mistakes"
# Registers a per-user Task Scheduler entry for its daemon. Known issue: some
# Windows Defender versions flag the (Go, unsigned) binary as a false
# positive - if the install vanishes, check Defender's protection history.
if (Get-Command no-mistakes -ErrorAction SilentlyContinue) {
    Write-Host "    already installed"
} else {
    try { Invoke-RestMethod https://raw.githubusercontent.com/kunchenguid/no-mistakes/main/docs/install.ps1 -ErrorAction Stop | Invoke-Expression }
    catch { Warn "no-mistakes install failed: $($_.Exception.Message)" }
}

$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
            [Environment]::GetEnvironmentVariable("Path", "User")

# ---------------------------------------------------------------------------
Step "FirstMate"
if (Test-Path (Join-Path $FM ".git")) {
    # Stay on current upstream across re-runs, but never touch a checkout with
    # local edits or local commits - fast-forward only.
    if (-not (git -C $FM status --porcelain)) {
        git -C $FM pull --ff-only -q
        if ($LASTEXITCODE -eq 0) { Write-Host "    updated $FM to current upstream" }
        else { Warn "Could not fast-forward FirstMate; leaving it as is." }
    } else { Warn "FirstMate has local changes; leaving it alone." }
} else {
    git clone https://github.com/kunchenguid/firstmate.git $FM 2>&1 | Select-Object -Last 1
}
New-Item -ItemType Directory -Force (Join-Path $FM "config")   | Out-Null
New-Item -ItemType Directory -Force (Join-Path $FM "projects") | Out-Null
# Defaults only: a re-run must not reset a backend or harness you chose since.
foreach ($pair in @(@("backend", "herdr"), @("crew-harness", "pi"))) {
    $file = Join-Path $FM "config\$($pair[0])"
    if (-not (Test-Path $file) -or -not (Get-Content $file -ErrorAction SilentlyContinue)) {
        Set-Content $file $pair[1] -Encoding ascii
    }
}
Write-Host "    backend: $((Get-Content (Join-Path $FM 'config\backend')).Trim()), crew harness: $((Get-Content (Join-Path $FM 'config\crew-harness')).Trim())"

# ---------------------------------------------------------------------------
Step "Configs"
# Windows symlinks need Developer Mode, so configs are copies, not links.
# Edit them in $Dotfiles and re-run this script to re-apply.
$configDir = Join-Path $env:USERPROFILE ".config"
New-Item -ItemType Directory -Force $configDir | Out-Null

# starship prompt
Backup-IfExists (Join-Path $configDir "starship.toml")
Copy-Item (Join-Path $Dotfiles "home\.config\starship.toml") (Join-Path $configDir "starship.toml") -Force
Write-Host "    starship.toml"

# herdr keybindings - herdr on Windows reads APPDATA\herdr\config.toml
$herdrDir = Join-Path $env:APPDATA "herdr"
New-Item -ItemType Directory -Force $herdrDir | Out-Null
Backup-IfExists (Join-Path $herdrDir "config.toml")
Copy-Item (Join-Path $Dotfiles "home\.config\herdr\config.toml") (Join-Path $herdrDir "config.toml") -Force
Write-Host "    herdr config.toml"

# PowerShell 7 profile - the native equivalent of home/.zshrc
$psDir = Join-Path $env:USERPROFILE "Documents\PowerShell"
New-Item -ItemType Directory -Force $psDir | Out-Null
Backup-IfExists (Join-Path $psDir "Microsoft.PowerShell_profile.ps1")
Copy-Item (Join-Path $Dotfiles "windows\Microsoft.PowerShell_profile.ps1") (Join-Path $psDir "Microsoft.PowerShell_profile.ps1") -Force
Write-Host "    PowerShell profile"

# neovim - LazyVim starter, never over an existing config
$nvimDir = Join-Path $env:LOCALAPPDATA "nvim"
if (Test-Path $nvimDir) {
    Write-Host "    keeping your existing nvim config"
} else {
    git clone --depth 1 https://github.com/LazyVim/starter $nvimDir 2>&1 | Select-Object -Last 1
    Remove-Item (Join-Path $nvimDir ".git") -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "    nvim (LazyVim starter)"
}

# Pi - Kun's theme, Calm extension, and settings. Copied over (merged into)
# the existing agent dir so herdr's generated hook file there survives.
$piAgent = Join-Path $env:USERPROFILE ".pi\agent"
New-Item -ItemType Directory -Force $piAgent | Out-Null
foreach ($d in "themes", "extensions") {
    Copy-Item (Join-Path $Dotfiles "home\.pi\agent\$d") $piAgent -Recurse -Force
}
foreach ($f in "models.json", "settings.json") {
    Backup-IfExists (Join-Path $piAgent $f)
    Copy-Item (Join-Path $Dotfiles "home\.pi\agent\$f") (Join-Path $piAgent $f) -Force
}
Write-Host "    pi theme, extensions, settings"

# One agent policy, three agents. Copies, same policy file.
foreach ($dest in @(
    (Join-Path $env:USERPROFILE ".claude\CLAUDE.md"),
    (Join-Path $env:USERPROFILE ".codex\AGENTS.md"),
    (Join-Path $env:USERPROFILE ".config\opencode\AGENTS.md"))) {
    New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
    if (-not (Test-Path $dest)) {
        Copy-Item (Join-Path $Dotfiles "home\AGENTS.md") $dest
        Write-Host "    $dest"
    } else {
        Write-Host "    kept existing $(Split-Path $dest -Leaf) at $(Split-Path (Split-Path $dest) -Leaf)"
    }
}

# ---------------------------------------------------------------------------
Step "Commands"
# quota-axi is shaped for agents; `quota` prints the same data for a human.
# bin/quota is python; a .cmd shim makes it callable from any Windows shell.
$localBin = Join-Path $env:USERPROFILE ".local\bin"
New-Item -ItemType Directory -Force $localBin | Out-Null
Set-Content (Join-Path $localBin "quota.cmd") "@python `"%USERPROFILE%\.kunfig\bin\quota`" %*" -Encoding ascii
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*$localBin*") {
    [Environment]::SetEnvironmentVariable("Path", "$userPath;$localBin", "User")
    Write-Host "    added $localBin to user PATH"
}
Write-Host "    quota"

# ---------------------------------------------------------------------------
Step "Agent integrations"
# pi must have initialized once before herdr can install its extension.
& (Join-Path $env:APPDATA "npm\pi.cmd") --version *> $null
New-Item -ItemType Directory -Force (Join-Path $env:USERPROFILE ".pi\agent\extensions") | Out-Null
foreach ($i in "pi", "claude", "opencode", "codex") {
    herdr integration install $i *> $null
    if ($LASTEXITCODE -ne 0) { Warn "Herdr $i integration needs attention." }
}
foreach ($t in "gh-axi", "chrome-devtools-axi", "lavish-axi") {
    & (Join-Path $env:APPDATA "npm\$t.cmd") setup hooks *> $null
    if ($LASTEXITCODE -ne 0) { Warn "$t hook setup needs attention." }
}
herdr integration status 2>$null | Select-Object -First 4 | ForEach-Object { Write-Host "    $_" }

Step "/kun skill"
# Kun's living knowledge base, refreshed daily. Ask any agent: /kun <anything>
npx -y skills add kunchenguid/kun -g -y *> $null
if ($LASTEXITCODE -eq 0) { Write-Host "    installed" }
else { Warn "Could not add the /kun skill. Run: npx skills add kunchenguid/kun -g" }

# ---------------------------------------------------------------------------
Step "Bootstrapping Neovim plugins"
nvim --headless "+Lazy! sync" +qa *> $null
Write-Host "    done (run :Lazy inside nvim if anything looks off)"

# ---------------------------------------------------------------------------
Step "Checking everything"
& (Join-Path $Dotfiles "verify.ps1")

Write-Host @"

  Done.

  Open WezTerm. It opens PowerShell 7 with the starship prompt.

  Next:
    claude            sign in to Claude Code
    firstmate         launch Herdr in the FirstMate workspace
    pi                start Pi (run this inside Herdr; approve trust + /login)

  Your config lives in $Dotfiles. Edit it there, re-run this script to apply.
  Nothing has touched your GitHub account. When you want your repos local,
  run 'gh auth login', then ask FirstMate to clone them - it maintains its
  own project registry, so let it do the cloning.

  Note: FirstMate on native Windows is community-pioneered, not supported
  upstream (their README says macOS/Linux). It works via Git Bash + the
  native Herdr backend; expect the watcher to be a little slower than on
  Linux. The WSL path (install.ps1 -Mode wsl) remains the conservative
  choice.

"@ -ForegroundColor Green
