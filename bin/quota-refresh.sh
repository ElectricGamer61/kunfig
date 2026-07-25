#!/usr/bin/env bash
# Refresh the cached quota snapshot. Run detached; never run inline in a
# prompt or status line, because quota-axi makes network calls.
set -uo pipefail

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/kunfig"
CACHE="$CACHE_DIR/quota.json"
LOCKDIR="$CACHE_DIR/quota.lock.d"

mkdir -p "$CACHE_DIR"

# Single refresher at a time. A lock older than two minutes belonged to a
# process that died, so take it over.
if ! mkdir "$LOCKDIR" 2>/dev/null; then
  age=$(( $(date +%s) - $(stat -c %Y "$LOCKDIR" 2>/dev/null || echo 0) ))
  [ "$age" -lt 120 ] && exit 0
  rmdir "$LOCKDIR" 2>/dev/null || true
  mkdir "$LOCKDIR" 2>/dev/null || exit 0
fi
trap 'rmdir "$LOCKDIR" 2>/dev/null || true' EXIT

# nvm's node is not on PATH for a non-login shell, so resolve it explicitly.
NODE_BIN="$(ls -d "$HOME"/.nvm/versions/node/*/bin 2>/dev/null | tail -1)"
export PATH="$HOME/.local/bin:${NODE_BIN:-}:$PATH"

command -v quota-axi >/dev/null 2>&1 || exit 0

if out="$(quota-axi --provider claude,codex --json 2>/dev/null)" && [ -n "$out" ]; then
  printf '%s' "$out" > "$CACHE.tmp" && mv "$CACHE.tmp" "$CACHE"
else
  # Touch anyway: a provider that is down should not make every render spawn
  # another doomed refresh.
  touch "$CACHE"
fi
