#!/usr/bin/env bash
set -euo pipefail

DEST_ROOT="${PROJECTS_DIR:-${FM_HOME:-$HOME/kun-agent-workspace}/projects}"
mkdir -p "$DEST_ROOT"

if ! gh auth status >/dev/null 2>&1; then
  echo "GitHub CLI is not authenticated."
  gh auth login
fi

OWNER="$(gh api user --jq .login)"
MODE="${1:-interactive}"

mapfile -t REPOS < <(
  gh repo list "$OWNER" --limit 1000 --json nameWithOwner,isArchived --jq '.[] | select(.isArchived == false) | .nameWithOwner'
)

if [ "${#REPOS[@]}" -eq 0 ]; then
  echo "No active repositories found for $OWNER."
  exit 0
fi

SELECTED=()
if [ "$MODE" = "--all" ]; then
  SELECTED=("${REPOS[@]}")
else
  echo "Available repositories:"
  for i in "${!REPOS[@]}"; do
    printf "%3d) %s\n" "$((i+1))" "${REPOS[$i]}"
  done
  echo
  read -r -p "Enter numbers separated by spaces, or type all: " CHOICE
  if [ "$CHOICE" = "all" ]; then
    SELECTED=("${REPOS[@]}")
  else
    for n in $CHOICE; do
      if [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le "${#REPOS[@]}" ]; then
        SELECTED+=("${REPOS[$((n-1))]}")
      fi
    done
  fi
fi

if [ "${#SELECTED[@]}" -eq 0 ]; then
  echo "Nothing selected."
  exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for repo in "${SELECTED[@]}"; do
  "$SCRIPT_DIR/add-repo.sh" "$repo"
done

"$SCRIPT_DIR/project-inventory.sh"
