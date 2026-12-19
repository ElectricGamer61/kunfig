#!/usr/bin/env bash
# kunfig - macOS. This is Kun's own platform, so this path tracks his upstream
# dotfiles closely (his are Nix-based; this uses plain Homebrew).
#
#   bash install/macos.sh
#
# Safe to re-run: every step checks before it installs, and anything it
# replaces is backed up.
set -euo pipefail

REPO_URL="https://github.com/ElectricGamer61/kunfig.git"
DOTFILES="$HOME/.kunfig"
FM="$HOME/kun-agent-workspace"
STAMP="$(date +%Y%m%d%H%M%S)"

log()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m    warning: %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31mERROR: %s\033[0m\n\n' "$*" >&2; exit 1; }

backup() {
  if [ -e "$1" ] || [ -L "$1" ]; then
    mv "$1" "$1.backup.$STAMP"
    echo "    backed up $(basename "$1")"
  fi
}
link() {
  local target="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  [ -L "$dest" ] && [ "$(readlink "$dest")" = "$target" ] && return 0
  backup "$dest"
  ln -sfn "$target" "$dest"
  echo "    $dest"
}

cat <<'BANNER'

  888                        .d888 d8b
  888                       d88P"  Y8P
  888  888 888  888 88888b. 888888 888  .d88b.
  888 .88P 888  888 888 "88b888    888 d88P"88b
  888888K  888  888 888  888888    888 888  888
  888 "88b Y88b 888 888  888888    888 Y88b 888
  888  888  "Y88888 888  888888    888  "Y88888
                                             888
  Kun's agentic engineering setup, on macOS
                                        .d88P"

BANNER

# ---------------------------------------------------------------------------
[ "$(uname -s)" = "Darwin" ] || die "This is the macOS path. Use install/linux.sh or install/wsl.sh instead."

# A fresh Homebrew is not on PATH until its shellenv runs: Apple Silicon keeps
# it in /opt/homebrew, Intel in /usr/local. Find it either way.
for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  command -v brew >/dev/null 2>&1 && break
  [ -x "$b" ] && eval "$("$b" shellenv)"
done
command -v brew >/dev/null 2>&1 \
  || die "Homebrew is required, and installing it needs your password. Run:
       /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"
       then re-run this installer."

# The Treehouse and No Mistakes installers use ~/.local/bin only when it is
# already on PATH, and otherwise fall back to /usr/local/bin with sudo - which
# stalls an agent-run install on a password prompt. Put it on PATH up front.
mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"

# Find the repo. This script lives in install/, so the repo root is one level
# up. If this was piped from curl there is no local checkout; clone one.
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd || true)"
if [ -z "$SRC" ] || [ ! -d "$SRC/home" ]; then
  log "Fetching kunfig"
  if [ -d "$DOTFILES/.git" ]; then
    git -C "$DOTFILES" pull --ff-only || warn "Could not update $DOTFILES."
  else
    git clone --depth 1 "$REPO_URL" "$DOTFILES"
  fi
  exec bash "$DOTFILES/install/macos.sh"
fi

# ---------------------------------------------------------------------------
log "Staging kunfig"
if [ "$SRC" != "$DOTFILES" ]; then
  if [ -d "$DOTFILES" ]; then
    echo "    $DOTFILES already exists; keeping it as the source of truth"
  else
    echo "    copying to $DOTFILES"
    mkdir -p "$DOTFILES"
    cp -r "$SRC/." "$DOTFILES/"
    find "$DOTFILES" -name '*.sh' -exec chmod +x {} +
  fi
else
  echo "    running from $DOTFILES"
fi

# ---------------------------------------------------------------------------
log "Homebrew packages"
brew install git gh jq ripgrep fd fzf lazygit neovim starship \
  zsh-autosuggestions zsh-syntax-highlighting \
  || warn "Some brew packages failed; verify.sh will name them."
command -v node >/dev/null 2>&1 || brew install node

log "WezTerm + Hack Nerd Font"
if ! command -v wezterm >/dev/null 2>&1 && [ ! -d /Applications/WezTerm.app ]; then
  brew install --cask wezterm
else
  echo "    wezterm already installed"
fi
brew install --cask font-hack-nerd-font 2>/dev/null || echo "    font already installed"

log "Infinitary"
# Kun's desktop harness: one first mate, a crew of agents, results as cards.
# Updates come through Homebrew when installed this way.
if [ -d /Applications/Infinitary.app ]; then
  echo "    already installed"
else
  brew install --cask infinitary-labs/tap/infinitary \
    || warn "Infinitary did not install. Download it from https://getinfinitary.com/downloads/"
fi

# ---------------------------------------------------------------------------
log "Pi"
command -v pi >/dev/null 2>&1 || npm install -g --ignore-scripts @earendil-works/pi-coding-agent
mkdir -p "$HOME/.pi/agent"

log "OpenCode"
command -v opencode >/dev/null 2>&1 || curl -fsSL https://opencode.ai/install | bash
mkdir -p "$HOME/.config/opencode/plugins"

log "Claude Code"
command -v claude >/dev/null 2>&1 || curl -fsSL https://claude.ai/install.sh | bash
mkdir -p "$HOME/.claude"

log "Herdr"
command -v herdr >/dev/null 2>&1 || curl -fsSL https://herdr.dev/install.sh | sh

log "Treehouse"
command -v treehouse >/dev/null 2>&1 || curl -fsSL https://kunchenguid.github.io/treehouse/install.sh | sh

log "No Mistakes"
command -v no-mistakes >/dev/null 2>&1 || \
  curl -fsSL https://raw.githubusercontent.com/kunchenguid/no-mistakes/main/docs/install.sh | sh

log "AXI tools"
AXI=(gh-axi chrome-devtools-axi lavish-axi tasks-axi quota-axi)
npm install -g --ignore-scripts "${AXI[@]}"
for t in "${AXI[@]}"; do
  command -v "$t" >/dev/null 2>&1 || { warn "$t needs its install scripts; retrying"; npm install -g "$t"; }
done

log "gnhf"
command -v gnhf >/dev/null 2>&1 || npm install -g gnhf

log "FirstMate"
if [ -d "$FM/.git" ]; then
  # Stay on current upstream across re-runs, but never touch a checkout with
  # local edits or local commits - fast-forward only.
  if [ -z "$(git -C "$FM" status --porcelain)" ]; then
    git -C "$FM" pull --ff-only -q && echo "    updated $FM to current upstream" \
      || warn "Could not fast-forward FirstMate; leaving it as is."
  else
    warn "FirstMate has local changes; leaving it alone."
  fi
else
  git clone https://github.com/kunchenguid/firstmate.git "$FM"
fi
mkdir -p "$FM/config" "$FM/projects"
# Defaults only: a re-run must not reset a backend or harness you chose since.
# Crewmates default to Claude Code, which uses a Claude subscription the
# compliant way. Claude reached through Pi is billed as extra usage instead.
[ -s "$FM/config/backend" ]      || printf 'herdr\n' > "$FM/config/backend"
[ -s "$FM/config/crew-harness" ] || printf 'claude\n' > "$FM/config/crew-harness"
echo "    backend: $(cat "$FM/config/backend"), crew harness: $(cat "$FM/config/crew-harness")"

# ---------------------------------------------------------------------------
log "Commands"
mkdir -p "$HOME/.local/bin"
# An older kunfig linked a `quota` script here. It is now a shell alias for
# `quota-axi --tui`, so drop the dangling link if one is left.
[ -L "$HOME/.local/bin/quota" ] && rm -f "$HOME/.local/bin/quota"
# bin/statusline.sh drives Claude Code's status line; keep it executable.
chmod +x "$DOTFILES/bin/"*.sh 2>/dev/null || true
echo "    statusline"

log "Linking configs"
# Real files stay in $DOTFILES and $HOME points at them, so editing the repo
# edits your live config with no rebuild step.
link "$DOTFILES/home/.config/wezterm"       "$HOME/.config/wezterm"
# A ~/.wezterm.lua competes with ~/.config/wezterm; move it aside.
[ -f "$HOME/.wezterm.lua" ] && [ ! -L "$HOME/.wezterm.lua" ] && backup "$HOME/.wezterm.lua"
link "$DOTFILES/home/.config/herdr"         "$HOME/.config/herdr"
# Claude settings are merged, not linked: herdr and the AXI tools write
# machine-specific hooks into this file, and a link would put those into this
# public repo. Each run merges the repo's theme and statusline over what is
# there, keeping the tools' hooks.
SETTINGS="$HOME/.claude/settings.json"
if [ -L "$SETTINGS" ]; then
  # An older kunfig linked it into the repo: keep its hooks as a real file,
  # then restore the repo's tracked copy to its clean state.
  cp "$SETTINGS" "$SETTINGS.tmp" && rm "$SETTINGS" && mv "$SETTINGS.tmp" "$SETTINGS"
  git -C "$DOTFILES" checkout -- home/.claude/settings.json 2>/dev/null || true
fi
[ -s "$SETTINGS" ] || echo '{}' > "$SETTINGS"
jq -s '.[0] * .[1]' "$SETTINGS" "$DOTFILES/home/.claude/settings.json" > "$SETTINGS.tmp" \
  && mv "$SETTINGS.tmp" "$SETTINGS" && echo "    $SETTINGS (theme and statusline merged in)"
link "$DOTFILES/home/.pi/agent/themes"        "$HOME/.pi/agent/themes"
link "$DOTFILES/home/.pi/agent/extensions"    "$HOME/.pi/agent/extensions"
link "$DOTFILES/home/.pi/agent/models.json"   "$HOME/.pi/agent/models.json"
link "$DOTFILES/home/.pi/agent/settings.json" "$HOME/.pi/agent/settings.json"
# One agent policy, three agents.
link "$DOTFILES/home/AGENTS.md" "$HOME/.claude/CLAUDE.md"
link "$DOTFILES/home/AGENTS.md" "$HOME/.codex/AGENTS.md"
link "$DOTFILES/home/AGENTS.md" "$HOME/.config/opencode/AGENTS.md"

log "Neovim (LazyVim)"
NVIM_DIR="$HOME/.config/nvim"
# An older kunfig linked Kun's own nvim config here; LazyVim replaces it.
if [ -L "$NVIM_DIR" ] && [[ "$(readlink "$NVIM_DIR")" == "$DOTFILES"* ]]; then
  backup "$NVIM_DIR"
fi
if [ -e "$NVIM_DIR" ]; then
  echo "    keeping your existing $NVIM_DIR"
else
  git clone --depth 1 https://github.com/LazyVim/starter "$NVIM_DIR"
  rm -rf "$NVIM_DIR/.git"
fi

# ---------------------------------------------------------------------------
log "Agent integrations"
# MUST run after the config step above: Herdr writes Pi's hook into the linked
# extensions dir (gitignored), and these hooks go into the real
# ~/.claude/settings.json, which the next run's merge keeps.
for i in pi opencode claude; do
  herdr integration install "$i" >/dev/null || warn "Herdr $i integration needs attention."
done
for t in gh-axi chrome-devtools-axi lavish-axi; do
  "$t" setup hooks >/dev/null || warn "$t hook setup needs attention."
done

log "/kun skill"
# Kun's living knowledge base, refreshed daily. Ask any agent: /kun <anything>
npx -y skills add kunchenguid/kun -g -y >/dev/null 2>&1 \
  && echo "    installed" || warn "Could not add the /kun skill. Run: npx skills add kunchenguid/kun -g"

# ---------------------------------------------------------------------------
log "Shell"
# macOS already ships zsh as the default shell; just install the config.
backup "$HOME/.zshrc";              cp "$DOTFILES/home/.zshrc" "$HOME/.zshrc"
mkdir -p "$HOME/.config"
backup "$HOME/.config/starship.toml"; cp "$DOTFILES/home/.config/starship.toml" "$HOME/.config/starship.toml"

# ---------------------------------------------------------------------------
log "Bootstrapping Neovim plugins"
nvim --headless "+Lazy! sync" +qa >/dev/null 2>&1 || warn "Plugin sync had trouble; run :Lazy inside nvim."

# ---------------------------------------------------------------------------
log "Checking everything"
if bash "$DOTFILES/verify.sh" >/tmp/kunfig-verify.log 2>&1; then
  echo "    all checks passed"
else
  warn "Some checks failed. Details:"
  grep -E '^(FAIL|MISS)' /tmp/kunfig-verify.log || true
  echo "    full log: /tmp/kunfig-verify.log"
fi

cat <<EOF

$(printf '\033[1;32m  Done.\033[0m')

  The steps below need you - sign-ins and trust prompts are yours by design:

    gh auth login     GitHub access for repos and gh-axi
    claude            sign in to Claude Code (Infinitary uses this copy too)
    Infinitary        open it from Applications and pick your AI providers
    firstmate         or the terminal route: Herdr in the FirstMate workspace,
                      then claude inside it - it becomes the first mate

  Your config lives in $DOTFILES. Edit it there; the changes are live.

EOF
