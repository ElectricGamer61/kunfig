#!/usr/bin/env bash
# kunfig - macOS. This is Kun's own platform, so this path is the closest to
# his upstream dotfiles (which are Nix-based; this uses plain Homebrew).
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

command -v brew >/dev/null 2>&1 \
  || die "Homebrew is required. Install it first: https://brew.sh"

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
  zsh-autosuggestions zsh-syntax-highlighting 2>/dev/null || true
command -v node >/dev/null 2>&1 || brew install node

log "WezTerm + Hack Nerd Font"
if ! command -v wezterm >/dev/null 2>&1 && [ ! -d /Applications/WezTerm.app ]; then
  brew install --cask wezterm
else
  echo "    wezterm already installed"
fi
brew install --cask font-hack-nerd-font 2>/dev/null || true

# ---------------------------------------------------------------------------
log "Pi"
command -v pi >/dev/null 2>&1 || npm install -g --ignore-scripts @earendil-works/pi-coding-agent
mkdir -p "$HOME/.pi/agent/extensions"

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
  echo "    already at $FM"
else
  git clone https://github.com/kunchenguid/firstmate.git "$FM"
fi
mkdir -p "$FM/config"
# tmux is FirstMate's reference backend and works fine on macOS; herdr is what
# Kun demos and what the other kunfig platforms use. Herdr keeps all four
# platforms identical, so that is the default here too.
printf 'herdr\n' > "$FM/config/backend"
printf 'pi\n'    > "$FM/config/crew-harness"

log "FirstMate jcode harness"
bash "$DOTFILES/firstmate/apply-overlay.sh" "$FM" \
  || warn "jcode is not installed as a FirstMate harness. FirstMate itself is fine; see $DOTFILES/firstmate/README.md."

# ---------------------------------------------------------------------------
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

log "Commands"
mkdir -p "$HOME/.local/bin"
ln -sfn "$DOTFILES/bin/quota" "$HOME/.local/bin/quota"
chmod +x "$DOTFILES/bin/"*.sh "$DOTFILES/bin/quota" 2>/dev/null || true
echo "    quota"

log "Linking configs"
# macOS uses Kun's original wezterm config semantics: no WSL domain, native blur.
if [ ! -f "$HOME/.wezterm.lua" ]; then
  cat > "$HOME/.wezterm.lua" <<'WEZ'
-- kunfig (macOS) - matches kunchenguid/dotfiles wezterm.lua
local wezterm = require("wezterm")
local config = wezterm.config_builder()
config.color_scheme = "rose-pine-moon"
config.font = wezterm.font("Hack Nerd Font")
config.font_size = 15.0
config.window_background_opacity = 0.8
config.macos_window_background_blur = 50
config.hide_tab_bar_if_only_one_tab = true
config.window_decorations = "RESIZE"
return config
WEZ
  echo "    wrote ~/.wezterm.lua"
else
  echo "    kept existing ~/.wezterm.lua"
fi
link "$DOTFILES/home/.config/herdr"         "$HOME/.config/herdr"
link "$DOTFILES/home/.config/nvim"          "$HOME/.config/nvim"
link "$DOTFILES/home/.claude/settings.json" "$HOME/.claude/settings.json"
link "$DOTFILES/home/AGENTS.md" "$HOME/.claude/CLAUDE.md"
link "$DOTFILES/home/AGENTS.md" "$HOME/.codex/AGENTS.md"
link "$DOTFILES/home/AGENTS.md" "$HOME/.config/opencode/AGENTS.md"

# ---------------------------------------------------------------------------
log "Agent integrations"
for i in pi opencode claude; do
  herdr integration install "$i" >/dev/null || warn "Herdr $i integration needs attention."
done
for t in gh-axi chrome-devtools-axi lavish-axi; do
  "$t" setup hooks >/dev/null || warn "$t hook setup needs attention."
done

# ---------------------------------------------------------------------------
log "Shell"
# macOS already ships zsh as the default shell; just install the config.
backup "$HOME/.zshrc";              cp "$DOTFILES/home/.zshrc" "$HOME/.zshrc"
mkdir -p "$HOME/.config"
backup "$HOME/.config/starship.toml"; cp "$DOTFILES/home/.config/starship.toml" "$HOME/.config/starship.toml"

mkdir -p "${FM_HOME:-$HOME/kun-agent-workspace}/projects"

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

  Open WezTerm.

  Next:
    claude            sign in to Claude Code
    firstmate         launch Herdr in the FirstMate workspace
    pi                start Pi (run this inside Herdr)

  Your config lives in $DOTFILES. Edit it there; the changes are live.

EOF
