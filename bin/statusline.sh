#!/usr/bin/env bash
# Claude Code status line: model, context used, quota left.
#
# Claude Code runs this on every render, so it must be fast and must never
# block. quota-axi makes network calls, so it is never called inline: this
# reads a cache and detaches a refresher when that cache goes stale.
#
# Wired up via statusLine.command in ~/.claude/settings.json.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/kunfig"
CACHE="$CACHE_DIR/quota.json"
MAX_AGE=120

mkdir -p "$CACHE_DIR"

input="$(cat)"
model="$(printf '%s' "$input" | jq -r '.model.display_name // empty' 2>/dev/null)"
ctx="$(printf '%s' "$input" | jq -r '.context_window.used_percentage // empty' 2>/dev/null)"

out="${model:-}"
[ -n "$ctx" ] && out="$out | ctx $(printf '%.0f' "$ctx")%"

# Detach the refresher so it survives this script exiting - a plain
# background job gets SIGHUP'd the moment the status line returns. setsid is
# the clean way on Linux/macOS; Git Bash (MSYS) does not ship setsid, so fall
# back to nohup there, which detaches from the terminal well enough for a
# short-lived refresher.
age=$MAX_AGE
[ -f "$CACHE" ] && age=$(( $(date +%s) - $(stat -c %Y "$CACHE" 2>/dev/null || echo 0) ))
if [ "$age" -ge "$MAX_AGE" ] && [ -x "$HERE/quota-refresh.sh" ]; then
  if command -v setsid >/dev/null 2>&1; then
    setsid "$HERE/quota-refresh.sh" >/dev/null 2>&1 < /dev/null &
  else
    nohup "$HERE/quota-refresh.sh" >/dev/null 2>&1 < /dev/null &
  fi
fi

# One group per provider, so two "wk" numbers cannot be confused for each
# other. Model-specific windows are skipped; they do not bound routine work.
if [ -s "$CACHE" ]; then
  quota="$(jq -r '
    [ .providers[]?
      | select(.state.status == "fresh")
      | . as $p
      | [ ( $p.windows[]? | select(.kind == "session") | "5h \(.percentRemaining)%" ),
          ( $p.windows[]? | select(.kind == "weekly")  | "wk \(.percentRemaining)%" ) ]
        | select(length > 0)
        | "\($p.provider) " + join(" ")
    ] | join("  ")
  ' "$CACHE" 2>/dev/null)"
  [ -n "$quota" ] && out="$out | $quota"
fi

printf '%s' "$out"
