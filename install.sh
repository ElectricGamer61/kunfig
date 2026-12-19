#!/usr/bin/env bash
# kunfig - platform dispatcher. Figures out where you are and runs the right
# installer:
#
#   WSL Ubuntu      -> install/wsl.sh
#   plain Linux     -> install/linux.sh
#   macOS           -> install/macos.sh
#   native Windows  -> told to run install.ps1 (PowerShell) instead
#
# From a checkout:   bash install.sh
# On a new machine:  curl -fsSL https://raw.githubusercontent.com/ElectricGamer61/kunfig/main/install.sh | bash
set -euo pipefail

REPO_URL="https://github.com/ElectricGamer61/kunfig.git"
DOTFILES="$HOME/.kunfig"

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    printf '\nThis is Git Bash on Windows. Use the PowerShell installer instead:\n\n'
    printf '  Set-ExecutionPolicy -Scope Process Bypass\n'
    printf '  .\\install.ps1\n\n'
    exit 1
    ;;
esac

# Piped from curl there is no checkout next to this script, so fetch one into
# ~/.kunfig and dispatch from there. A checkout is detected by its install/ dir.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo "")"
if [ -z "$HERE" ] || [ ! -d "$HERE/install" ]; then
  command -v git >/dev/null 2>&1 || {
    printf 'git is required. On macOS install Homebrew first (https://brew.sh),\n'
    printf 'which brings git with it. On Linux: sudo apt install -y git\n'
    exit 1
  }
  if [ -d "$DOTFILES/.git" ]; then
    git -C "$DOTFILES" pull --ff-only || printf 'warning: could not update %s\n' "$DOTFILES"
  else
    git clone --depth 1 "$REPO_URL" "$DOTFILES"
  fi
  HERE="$DOTFILES"
fi

case "$(uname -s)" in
  Darwin)
    exec bash "$HERE/install/macos.sh"
    ;;
  Linux)
    if [ -f /proc/version ] && grep -qi microsoft /proc/version; then
      exec bash "$HERE/install/wsl.sh"
    fi
    exec bash "$HERE/install/linux.sh"
    ;;
  *)
    printf 'Unsupported platform: %s\n' "$(uname -s)" >&2
    exit 1
    ;;
esac
