#!/usr/bin/env bash
# kunfig - the WSL path. Run this inside WSL Ubuntu.
# (Plain Linux uses install/linux.sh, macOS install/macos.sh,
#  native Windows install\windows.ps1.)
#
#   bash install/wsl.sh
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
  Kun's agentic engineering setup, on Windows + WSL
                                        .d88P"

BANNER

# ---------------------------------------------------------------------------
# Preflight. Fail early and say exactly what is wrong.
# ---------------------------------------------------------------------------
[ -f /proc/version ] && grep -qi microsoft /proc/version \
  || die "This is the Linux half. Run it inside WSL Ubuntu, not on Windows.
       On Windows, run install.ps1 from an elevated PowerShell first."

command -v apt >/dev/null 2>&1 \
  || die "This expects Ubuntu or Debian (apt not found)."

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
  exec bash "$DOTFILES/install/wsl.sh"
fi

# ---------------------------------------------------------------------------
log "This needs your password once"
echo "    Everything after this runs without prompting."
sudo -v

# Keep the sudo timestamp alive so a slow download cannot make it expire
# halfway through and stall waiting for input nobody is watching for.
while true; do sudo -n true; sleep 50; kill -0 "$$" 2>/dev/null || exit; done 2>/dev/null &
SUDO_KEEPALIVE=$!
trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null || true' EXIT

# ---------------------------------------------------------------------------
log "Staging kunfig into WSL"
# Configs must live on the Linux filesystem. Running them off /mnt/c is slow,
# breaks file permissions, and ties the setup to a mounted Windows drive.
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
  zsh zsh-autosuggestions zsh-syntax-highlighting \
  libnss3 libasound2t64 libxss1
sudo apt install -y lazygit 2>/dev/null || warn "lazygit not in apt; will fetch it from upstream"

# Ubuntu ships fd as fdfind to avoid a name clash; the configs expect `fd`.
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
log "Node (Linux-native, via nvm)"
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] || curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
# nvm.sh reads unset variables internally, so `set -u` has to come off here.
set +u; . "$NVM_DIR/nvm.sh"; nvm install --lts; nvm alias default 'lts/*'; nvm use --lts; set -u
hash -r

# The most common way this setup breaks: Linux picking up Windows Node.
for c in node npm; do
  p="$(command -v "$c")"
  [[ "$p" == /mnt/c/* ]] && die "$c resolves to the Windows install at $p.
       Fix your PATH so the WSL copy wins, then re-run."
done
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
# Lifecycle scripts off by default. If a package genuinely needs its postinstall
# to produce a working binary, retry that one and say so, rather than silently
# leaving a broken command behind.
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

log "Browser handoff"
# WSL has no browser, so anything that opens a URL - codex login, gh auth,
# herdr - fails silently with "No such file or directory". Ubuntu dropped the
# wslu package that used to solve this, so ship a minimal equivalent.
cat > "$HOME/.local/bin/wslview" <<'WSLVIEW'
#!/usr/bin/env bash
# Open a URL or file with the Windows default application.
set -euo pipefail
[ $# -ge 1 ] || { echo "usage: wslview <url-or-file>" >&2; exit 2; }
target="$1"
# Local paths need translating to Windows form; URLs pass through untouched.
if [ -e "$target" ]; then
  target="$(wslpath -w "$(readlink -f "$target")")"
fi
powershell.exe -NoProfile -NonInteractive \
  -Command "Start-Process -- '$target'" >/dev/null 2>&1
WSLVIEW
chmod +x "$HOME/.local/bin/wslview"

# Most CLIs call xdg-open rather than reading $BROWSER.
printf '#!/usr/bin/env bash\nexec "$HOME/.local/bin/wslview" "$@"\n' > "$HOME/.local/bin/xdg-open"
chmod +x "$HOME/.local/bin/xdg-open"
ln -sfn "$HOME/.local/bin/wslview" "$HOME/.local/bin/sensible-browser"
ln -sfn "$HOME/.local/bin/wslview" "$HOME/.local/bin/x-www-browser"
echo "    wslview, xdg-open, sensible-browser"

log "Commands"
# An older kunfig linked a `quota` script here. It is now a shell alias for
# `quota-axi --tui`, so drop the dangling link if one is left.
[ -L "$HOME/.local/bin/quota" ] && rm -f "$HOME/.local/bin/quota"
# bin/statusline.sh drives Claude Code's status line; keep it executable.
chmod +x "$DOTFILES/bin/"*.sh 2>/dev/null || true
echo "    statusline"

log "Linking configs"
# The real files stay in $DOTFILES and $HOME points at them, so editing the
# repo edits your live config with no rebuild step.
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
HOOKS="$(jq '[.hooks.SessionStart[]?.hooks[]?.command] | length' "$HOME/.claude/settings.json" 2>/dev/null || echo 0)"
[ "$HOOKS" -ge 4 ] && echo "    $HOOKS Claude session hooks registered" \
  || warn "Expected 4+ Claude session hooks, found $HOOKS."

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

# Keep bash usable for anyone who drops back into it.
touch "$HOME/.bashrc"
for l in 'export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"' \
         'alias firstmate="cd ~/kun-agent-workspace && herdr"'; do
  grep -qxF "$l" "$HOME/.bashrc" || echo "$l" >> "$HOME/.bashrc"
done

mkdir -p "${FM_HOME:-$HOME/kun-agent-workspace}/projects"

# ---------------------------------------------------------------------------
log "Bootstrapping Neovim plugins"
nvim --headless "+Lazy! sync" +qa >/dev/null 2>&1 || warn "Plugin sync had trouble; run :Lazy inside nvim."
echo "    $(ls "$HOME/.local/share/nvim/lazy" 2>/dev/null | wc -l) plugins installed"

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

  Open WezTerm. It drops you straight into this shell.

  Next:
    claude            sign in to Claude Code
    firstmate         launch Herdr in the FirstMate workspace
    claude            run it again inside Herdr: it becomes the first mate

  Your config lives in $DOTFILES. Edit it there; the changes are live.
  Nothing has touched your GitHub account. When you want your repos local,
  run 'gh auth login', then ask FirstMate to clone them - it maintains its
  own project registry, so let it do the cloning.

EOF
