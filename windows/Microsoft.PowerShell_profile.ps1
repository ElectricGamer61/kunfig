# kunfig - PowerShell 7 profile (the native-Windows port of home/.zshrc)
# The zsh plugins map to PSReadLine features:
#   zsh-autosuggestions      -> PredictionSource History (ghost text), Ctrl+F accepts
#   zsh-syntax-highlighting  -> PSReadLine token coloring (on by default)

$env:EDITOR = "nvim"

# Ghost text from your history. Ctrl+F accepts the suggestion, like Kun's zsh.
# Guarded: predictions need a real terminal, so this throws when the profile is
# loaded with output redirected (scripts, captured sessions, CI). The shortcuts
# below must still load in those sessions, so a failure here is not fatal.
if ($Host.Name -eq "ConsoleHost") {
    try {
        Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView
        Set-PSReadLineKeyHandler -Chord Ctrl+f -Function AcceptSuggestion
    } catch {
        # No virtual-terminal support in this host; plain editing still works.
    }
}

# git
function ..   { Set-Location .. }
function add  { git add . @args }
function push { git push @args }
function pull { git pull @args }
function m    { git switch main }
function lg   { lazygit @args }

# workflow
function firstmate { Set-Location "$HOME\kun-agent-workspace"; herdr }
function fm        { Set-Location "$HOME\kun-agent-workspace" }
function projects  { Set-Location "$HOME\kun-agent-workspace\projects" }
function kunfig    { Set-Location "$HOME\.kunfig" }
function quota     { quota-axi --tui @args }   # live subscription quota, q to quit

# Kun's dotfiles also alias `cc` to `claude --dangerously-skip-permissions` and
# `co` to `codex --full-auto`. Left out on purpose: they let an agent run any
# command without asking you first. Add them yourself once you know the tradeoff.

# starship prompt (config: ~\.config\starship.toml)
$env:STARSHIP_CONFIG = "$HOME\.config\starship.toml"
if (Get-Command starship -ErrorAction SilentlyContinue) {
    Invoke-Expression (&starship init powershell)
}
