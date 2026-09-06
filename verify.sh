#!/usr/bin/env bash
# Checks every requirement of the workflow on WSL, Linux, or macOS.
# (Native Windows uses verify.ps1.) Exit 0 means the setup is complete.
set -u

FAIL=0
FM="$HOME/kun-agent-workspace"
DOTFILES="$HOME/.kunfig"

export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"

check() {
  if command -v "$1" >/dev/null 2>&1; then
    printf "OK   %-22s %s\n" "$1" "$(command -v "$1")"
  else
    printf "MISS %-22s\n" "$1"; FAIL=1
  fi
}

ok()   { printf "OK   %s\n" "$*"; }
bad()  { printf "FAIL %s\n" "$*"; FAIL=1; }
note() { printf "NOTE %s\n" "$*"; }

echo "== Agent stack =="
for c in pi herdr opencode claude treehouse no-mistakes gnhf \
         gh-axi chrome-devtools-axi lavish-axi tasks-axi quota-axi; do check "$c"; done

echo
echo "== Shell and CLI =="
for c in git gh jq node npm zsh starship nvim rg fd fzf lazygit; do check "$c"; done

if [ -f /proc/version ] && grep -qi microsoft /proc/version 2>/dev/null; then
  echo
  echo "== WSL-native paths =="
  # A Linux tool resolving under /mnt/c is the Windows copy leaking in. It will
  # appear to work and then fail in confusing ways. Only meaningful on WSL.
  for c in node npm pi herdr opencode claude; do
    p="$(command -v "$c" 2>/dev/null || true)"
    if [ -z "$p" ]; then
      printf "SKIP %-22s not installed\n" "$c"
    elif [[ "$p" == /mnt/c/* ]]; then
      bad "$c points at the Windows install: $p"
    else
      printf "OK   %-22s %s\n" "$c" "$p"
    fi
  done
fi

echo
echo "== Config links =="
for pair in \
  "$HOME/.config/herdr|herdr keybindings" \
  "$HOME/.config/nvim|neovim config" \
  "$HOME/.claude/settings.json|claude settings" \
  "$HOME/.claude/CLAUDE.md|agent policy (claude)" \
  "$HOME/.codex/AGENTS.md|agent policy (codex)" \
  "$HOME/.config/opencode/AGENTS.md|agent policy (opencode)"; do
  path="${pair%%|*}"; label="${pair##*|}"
  if [ -e "$path" ]; then ok "$label -> $(readlink -f "$path" 2>/dev/null || echo "$path")"
  else bad "$label missing at $path"; fi
done

[ -f "$HOME/.zshrc" ] && ok ".zshrc present" || bad ".zshrc missing"
[ -f "$HOME/.config/starship.toml" ] && ok "starship.toml present" || bad "starship.toml missing"
[ -d "$DOTFILES" ] && ok "kunfig at $DOTFILES" || bad "no kunfig at $DOTFILES"

echo
echo "== Herdr integrations =="
herdr integration status 2>/dev/null || bad "could not read herdr integration status"

echo
echo "== FirstMate =="
[ -d "$FM/.git" ] && ok "$FM" || bad "FirstMate missing at $FM"
[ "$(cat "$FM/config/backend" 2>/dev/null)" = "herdr" ] && ok "backend: herdr" || bad "backend is not herdr"
[ "$(cat "$FM/config/crew-harness" 2>/dev/null)" = "pi" ] && ok "crew harness: pi" || bad "crew harness is not pi"

# The jcode overlay is additive: FirstMate works without it, so a missing
# overlay is a NOTE, not a failure. A half-applied one would be a failure, and
# apply-overlay.sh cannot leave that state behind.
if [ -f "$FM/bin/fm-jcode-lifecycle-hook.sh" ]; then
  ok "jcode harness overlay on $(git -C "$FM" symbolic-ref --short HEAD 2>/dev/null || echo 'a detached HEAD')"
else
  note "jcode is not installed as a FirstMate harness. Re-run: $DOTFILES/firstmate/apply-overlay.sh"
fi

echo
echo "== GitHub =="
# Not a failure. The stack installs and runs fine unauthenticated; signing in
# is a separate decision, and gh-axi only needs it when you point it at a repo.
if gh auth status 2>/dev/null; then
  :
else
  note "gh is not authenticated. Optional until you want repo access: gh auth login"
fi

echo
echo "== Projects =="
PROJ="${FM_HOME:-$HOME/kun-agent-workspace}/projects"
[ -d "$PROJ" ] && ok "$PROJ" || bad "missing $PROJ"

echo
if [ "$FAIL" -eq 0 ]; then
  echo "All required checks passed."
else
  echo "One or more checks failed. Re-run install.sh, or fix the items above."
fi
exit "$FAIL"
