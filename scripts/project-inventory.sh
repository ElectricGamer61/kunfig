#!/usr/bin/env bash
set -euo pipefail

ROOT="${PROJECTS_DIR:-${FM_HOME:-$HOME/kun-agent-workspace}/projects}"
mkdir -p "$ROOT"

printf "%-24s %-12s %-8s %-10s %s\n" "PROJECT" "BRANCH" "STATUS" "AGENTS" "REMOTE"
printf "%-24s %-12s %-8s %-10s %s\n" "-------" "------" "------" "------" "------"

found=0
while IFS= read -r -d '' gitdir; do
  repo="${gitdir%/.git}"
  name="$(basename "$repo")"
  branch="$(git -C "$repo" branch --show-current 2>/dev/null || echo detached)"
  if [ -n "$(git -C "$repo" status --porcelain 2>/dev/null)" ]; then status="dirty"; else status="clean"; fi
  if [ -f "$repo/AGENTS.md" ]; then agents="yes"; else agents="no"; fi
  remote="$(git -C "$repo" remote get-url origin 2>/dev/null || echo none)"
  printf "%-24s %-12s %-8s %-10s %s\n" "$name" "$branch" "$status" "$agents" "$remote"
  found=1
done < <(find "$ROOT" -mindepth 2 -maxdepth 2 -type d -name .git -print0 2>/dev/null)

if [ "$found" -eq 0 ]; then
  echo "No Git repositories found under $ROOT."
fi
