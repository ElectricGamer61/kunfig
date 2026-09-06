# Checks every requirement of the native-Windows workflow.
# Exit 0 means the setup is complete. (WSL/Linux/macOS use verify.sh.)
$ErrorActionPreference = "SilentlyContinue"
$script:Fail = 0

$FM       = Join-Path $env:USERPROFILE "kun-agent-workspace"
$Dotfiles = Join-Path $env:USERPROFILE ".kunfig"

# Tools installed by install\windows.ps1 that may not be on this session's PATH yet
$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
            [Environment]::GetEnvironmentVariable("Path", "User") + ";" +
            (Join-Path $env:APPDATA "npm")

function Check($cmd) {
    $c = Get-Command $cmd -ErrorAction SilentlyContinue
    if ($c) { "OK   {0,-22} {1}" -f $cmd, $c.Source }
    else    { "MISS {0,-22}" -f $cmd; $script:Fail = 1 }
}
function Ok($m)   { "OK   $m" }
function Bad($m)  { "FAIL $m"; $script:Fail = 1 }
function Note($m) { "NOTE $m" }

"== Agent stack =="
foreach ($c in "pi","herdr","opencode","claude","treehouse","no-mistakes","gnhf",
               "gh-axi","chrome-devtools-axi","lavish-axi","tasks-axi","quota-axi") { Check $c }

""
"== Shell and CLI =="
foreach ($c in "git","gh","jq","node","npm","pwsh","starship","nvim","rg","fd","fzf","lazygit","python") { Check $c }

""
"== Git Bash (FirstMate's harness scripts run under it) =="
# Not just any bash: C:\Windows\System32\bash.exe is the WSL launcher, which
# is exactly what a native setup must NOT fall through to.
$gitBash = Join-Path $env:ProgramFiles "Git\bin\bash.exe"
if (Test-Path $gitBash) {
    Ok "Git Bash -> $gitBash"
} else {
    $bash = Get-Command bash -ErrorAction SilentlyContinue
    if ($bash -and $bash.Source -notlike "*System32*") { Ok "bash -> $($bash.Source)" }
    else { Bad "Git Bash not found - install Git for Windows (System32\bash.exe is the WSL launcher, not a shell)" }
}

""
"== Config files =="
foreach ($pair in @(
    @((Join-Path $env:USERPROFILE ".wezterm.lua"),                                  "wezterm config"),
    @((Join-Path $env:USERPROFILE ".config\starship.toml"),                         "starship.toml"),
    @((Join-Path $env:APPDATA "herdr\config.toml"),                                 "herdr keybindings"),
    @((Join-Path $env:USERPROFILE "Documents\PowerShell\Microsoft.PowerShell_profile.ps1"), "PowerShell profile"),
    @((Join-Path $env:USERPROFILE ".claude\CLAUDE.md"),                             "agent policy (claude)"),
    @((Join-Path $env:USERPROFILE ".codex\AGENTS.md"),                              "agent policy (codex)"),
    @((Join-Path $env:USERPROFILE ".config\opencode\AGENTS.md"),                    "agent policy (opencode)"))) {
    $path, $label = $pair
    if (Test-Path $path) { Ok "$label" } else { Bad "$label missing at $path" }
}
if (Test-Path $Dotfiles) { Ok "kunfig at $Dotfiles" } else { Bad "no kunfig at $Dotfiles" }

""
"== Herdr =="
$status = herdr status --json 2>$null | ConvertFrom-Json
if ($status) {
    $proto = $status.client.protocol
    if ($proto -ge 14) { Ok "herdr $($status.client.version), protocol $proto (FirstMate needs >=14)" }
    else               { Bad "herdr protocol $proto is below FirstMate's floor of 14" }
} else { Bad "could not read herdr status" }
herdr integration status 2>$null | ForEach-Object { "     $_" }

""
"== FirstMate =="
if (Test-Path (Join-Path $FM ".git")) { Ok $FM } else { Bad "FirstMate missing at $FM" }
$backend = (Get-Content (Join-Path $FM "config\backend") -ErrorAction SilentlyContinue | Select-Object -First 1)
$crew    = (Get-Content (Join-Path $FM "config\crew-harness") -ErrorAction SilentlyContinue | Select-Object -First 1)
if ("$backend".Trim() -eq "herdr") { Ok "backend: herdr" } else { Bad "backend is '$backend', expected herdr (tmux does not exist on native Windows)" }
if ("$crew".Trim() -eq "pi")       { Ok "crew harness: pi" } else { Bad "crew harness is '$crew', expected pi" }
if (Test-Path (Join-Path $FM "projects")) { Ok "projects\" } else { Bad "missing $FM\projects" }

if (Test-Path (Join-Path $FM "bin\fm-jcode-lifecycle-hook.sh")) {
    Ok "jcode harness overlay applied"
} else {
    Note "jcode is not installed as a FirstMate harness. Re-run: bash $Dotfiles\firstmate\apply-overlay.sh"
}

""
"== GitHub =="
$auth = gh auth status 2>&1
if ($LASTEXITCODE -eq 0) { $auth | Select-Object -First 2 | ForEach-Object { "     $_" } }
else { Note "gh is not authenticated. Optional until you want repo access: gh auth login" }

""
if ($script:Fail -eq 0) { "All required checks passed." } else { "One or more checks failed. Re-run install\windows.ps1, or fix the items above." }
exit $script:Fail
