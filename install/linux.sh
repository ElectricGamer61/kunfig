#!/usr/bin/env bash
# kunfig - plain Linux (Debian/Ubuntu). Not for WSL - that path is
# install/wsl.sh, which adds the Windows browser handoff this one doesn't need.
#
#   bash install/linux.sh
#
# Asks for your password once, then installs everything. Safe to re-run:
# every step checks before it installs, and anything it replaces is backed up.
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
  Kun's agentic engineering setup, on Linux
                                        .d88P"

BANNER

# ---------------------------------------------------------------------------
# Preflight. Fail early and say exactly what is wrong.
# ---------------------------------------------------------------------------
if [ -f /proc/version ] && grep -qi microsoft /proc/version; then
  die "This looks like WSL. Use the WSL path instead: bash install/wsl.sh"
fi

command -v apt >/dev/null 2>&1 \
  || die "This expects Debian or Ubuntu (apt not found). For another distro,
       read this script and translate the package steps - everything after
       'System packages' is distro-neutral."

[ "$(id -u)" -ne 0 ] \
  || die "Do not run this with sudo. Run it as your normal user;
       it will ask for your password when it needs to."

# Find the repo. This script lives in install/, so the repo root is one level
# up. If this was piped from curl there is no local checkout; clone one and
# hand off to it.
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd || true)"
if [ -z "$SRC" ] || [ ! -d "$SRC/home" ]; then
  log "Fetching kunfig"
  command -v git >/dev/null 2>&1 || { sudo apt update && sudo apt install -y git; }
  if [ -d "$DOTFILES/.git" ]; then
    git -C "$DOTFILES" pull --ff-only || warn "Could not update $DOTFILES."
  else
    git clone --depth 1 "$REPO_URL" "$DOTFILES"
  fi
  exec bash "$DOTFILES/install/linux.sh"
fi

# ---------------------------------------------------------------------------
log "This needs your password once"
echo "    Everything after this runs without prompting."
sudo -v
while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &
SUDO_KEEPALIVE=$!
trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null || true' EXIT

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
log "System packages"
sudo apt update
sudo apt install -y \
  git jq curl unzip ca-certificates gnupg build-essential \
  ripgrep fd-find fzf neovim \
  zsh zsh-autosuggestions zsh-syntax-highlighting
sudo apt install -y lazygit 2>/dev/null || warn "lazygit not in apt; will fetch it from upstream"

mkdir -p "$HOME/.local/bin"
if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then
  ln -sfn "$(command -v fdfind)" "$HOME/.local/bin/fd"
fi
export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"

if ! command -v lazygit >/dev/null 2>&1; then
  LG="$(curl -fsSL https://api.github.com/repos/jesseduffield/lazygit/releases/latest | jq -r .tag_name | tr -d v)"
  curl -fsSL "https://github.com/jesseduffield/lazygit/releases/latest/download/lazygit_${LG}_Linux_x86_64.tar.gz" \
    | tar -xz -C "$HOME/.local/bin" lazygit || warn "lazygit install failed; continuing."
fi

log "WezTerm"
if command -v wezterm >/dev/null 2>&1; then
  echo "    already installed"
else
  curl -fsSL https://apt.fury.io/wez/gpg.key \
    | sudo gpg --yes --dearmor -o /usr/share/keyrings/wezterm-fury.gpg
  echo 'deb [signed-by=/usr/share/keyrings/wezterm-fury.gpg] https://apt.fury.io/wez/ * *' \
    | sudo tee /etc/apt/sources.list.d/wezterm.list >/dev/null
  sudo chmod 644 /usr/share/keyrings/wezterm-fury.gpg
  sudo apt update && sudo apt install -y wezterm \
    || warn "WezTerm install failed; see https://wezterm.org/install/linux.html"
fi

log "Hack Nerd Font"
if fc-list 2>/dev/null | grep -qi "Hack Nerd Font"; then
  echo "    already installed"
else
  TMPF="$(mktemp -d)"
  curl -fsSL -o "$TMPF/Hack.zip" \
    "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Hack.zip"
  mkdir -p "$HOME/.local/share/fonts"
  unzip -oq "$TMPF/Hack.zip" -d "$HOME/.local/share/fonts"
  fc-cache -f >/dev/null 2>&1 || true
  rm -rf "$TMPF"
  echo "    installed"
fi

log "GitHub CLI"
if command -v gh >/dev/null 2>&1; then
  echo "    already installed"
else
  sudo mkdir -p -m 755 /etc/apt/keyrings
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  sudo apt update && sudo apt install -y gh
fi

# ---------------------------------------------------------------------------
log "Node (via nvm)"
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] || curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
set +u; . "$NVM_DIR/nvm.sh"; nvm install --lts; nvm alias default 'lts/*'; nvm use --lts; set -u
hash -r
echo "    node $(node -v)"

# ---------------------------------------------------------------------------
log "Starship prompt"
command -v starship >/dev/null 2>&1 || \
  curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin"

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
mkdir -p "$FM/config"
# Defaults only: a re-run must not reset a backend or harness you chose since.
# Crewmates default to Claude Code, which uses a Claude subscription the
# compliant way. Claude reached through Pi is billed as extra usage instead.
[ -s "$FM/config/backend" ]      || printf 'herdr\n' > "$FM/config/backend"
[ -s "$FM/config/crew-harness" ] || printf 'claude\n' > "$FM/config/crew-harness"
echo "    backend: $(cat "$FM/config/backend"), crew harness: $(cat "$FM/config/crew-harness")"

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
# An older kunfig linked a `quota` script here. It is now a shell alias for
# `quota-axi --tui`, so drop the dangling link if one is left.
[ -L "$HOME/.local/bin/quota" ] && rm -f "$HOME/.local/bin/quota"
# bin/statusline.sh drives Claude Code's status line; keep it executable.
chmod +x "$DOTFILES/bin/"*.sh 2>/dev/null || true
echo "    statusline"

log "Linking configs"
link "$DOTFILES/home/.config/wezterm"       "$HOME/.config/wezterm"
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
backup "$HOME/.zshrc";              cp "$DOTFILES/home/.zshrc" "$HOME/.zshrc"
mkdir -p "$HOME/.config"
backup "$HOME/.config/starship.toml"; cp "$DOTFILES/home/.config/starship.toml" "$HOME/.config/starship.toml"

if [ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]; then
  sudo chsh -s "$(command -v zsh)" "$USER" && echo "    default shell is now zsh" \
    || warn "Could not change shell. Run: chsh -s $(command -v zsh)"
fi

touch "$HOME/.bashrc"
for l in 'export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"' \
         'alias firstmate="cd ~/kun-agent-workspace && herdr"'; do
  grep -qxF "$l" "$HOME/.bashrc" || echo "$l" >> "$HOME/.bashrc"
done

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
    claude            run it again inside Herdr: it becomes the first mate

  Your config lives in $DOTFILES. Edit it there; the changes are live.

EOF
