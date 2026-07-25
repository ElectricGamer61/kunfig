#!/usr/bin/env bash
set -euo pipefail

URL="${1:-}"
NAME="${2:-}"
DEST_ROOT="${PROJECTS_DIR:-${FM_HOME:-$HOME/kun-agent-workspace}/projects}"

if [ -z "$URL" ]; then
  echo "Usage: $0 <github-url-or-owner/repo> [local-name]"
  exit 2
fi

mkdir -p "$DEST_ROOT"

if [[ "$URL" != http* && "$URL" != git@* ]]; then
  SLUG="$URL"
  URL="https://github.com/$SLUG.git"
else
  SLUG="${URL#https://github.com/}"
  SLUG="${SLUG#git@github.com:}"
  SLUG="${SLUG%.git}"
fi

if [ -z "$NAME" ]; then
  NAME="${SLUG##*/}"
fi

DEST="$DEST_ROOT/$NAME"

if [ -e "$DEST" ]; then
  echo "SKIP: $DEST already exists."
  if [ -d "$DEST/.git" ]; then
    echo "Remote: $(git -C "$DEST" remote get-url origin 2>/dev/null || echo unknown)"
    echo "Branch: $(git -C "$DEST" branch --show-current 2>/dev/null || echo unknown)"
    git -C "$DEST" status --short
  fi
  exit 0
fi

echo "Cloning $URL -> $DEST"
gh repo clone "$SLUG" "$DEST" 2>/dev/null || git clone "$URL" "$DEST"

echo "Done: $DEST"
echo "Use with FirstMate:"
echo "Dispatch a Scout to inspect $DEST. Do not modify anything."
