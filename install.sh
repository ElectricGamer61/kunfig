#!/usr/bin/env bash
# kunfig - platform dispatcher. Figures out where you are and runs the right
# installer:
#
#   WSL Ubuntu      -> install/wsl.sh
#   plain Linux     -> install/linux.sh
#   macOS           -> install/macos.sh
#   native Windows  -> told to run install.ps1 (PowerShell) instead
#
#   bash install.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || echo "")"

case "$(uname -s)" in
  Darwin)
    exec bash "${HERE:-.}/install/macos.sh"
    ;;
  Linux)
    if [ -f /proc/version ] && grep -qi microsoft /proc/version; then
      exec bash "${HERE:-.}/install/wsl.sh"
    fi
    exec bash "${HERE:-.}/install/linux.sh"
    ;;
  MINGW*|MSYS*|CYGWIN*)
    printf '\nThis is Git Bash on Windows. Use the PowerShell installer instead:\n\n'
    printf '  Set-ExecutionPolicy -Scope Process Bypass\n'
    printf '  .\\install.ps1\n\n'
    exit 1
    ;;
  *)
    printf 'Unsupported platform: %s\n' "$(uname -s)" >&2
    exit 1
    ;;
esac
