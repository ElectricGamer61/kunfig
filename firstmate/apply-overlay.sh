#!/usr/bin/env bash
# Rebuild the kunfig jcode overlay on top of a freshly cloned FirstMate.
#
#   firstmate/apply-overlay.sh [firstmate-checkout]   # default: ~/kun-agent-workspace
#
# FirstMate is cloned from kunchenguid/firstmate, which this repo has no write
# access to, so the jcode harness adapter lives here as a patch series and is
# replayed onto the clone at install time. See firstmate/README.md for why a
# rebuilt branch rather than vendored file copies.
#
# Safe to re-run: it rebuilds OVERLAY_BRANCH from the current upstream main
# every time, so a later run picks up upstream changes and reapplies the same
# three commits on top of them. It never touches a dirty tree and never rewrites
# a branch it does not own.
set -euo pipefail

FM="${1:-${FM_HOME:-$HOME/kun-agent-workspace}}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCHES="$HERE/patches"
OVERLAY_BRANCH="${KUNFIG_OVERLAY_BRANCH:-kunfig/jcode-harness}"
UPSTREAM_BRANCH="${KUNFIG_UPSTREAM_BRANCH:-main}"

log()  { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33m    warning: %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31m    error: %s\033[0m\n' "$*" >&2; exit 1; }

[ -d "$PATCHES" ] || die "no patch series at $PATCHES"
shopt -s nullglob
SERIES=("$PATCHES"/*.patch)
shopt -u nullglob
[ ${#SERIES[@]} -gt 0 ] || die "patch series at $PATCHES is empty"

[ -d "$FM/.git" ] || die "$FM is not a git checkout; clone FirstMate first"
[ -f "$FM/bin/fm-spawn.sh" ] || die "$FM does not look like a FirstMate checkout (no bin/fm-spawn.sh)"

git -C "$FM" rev-parse --verify --quiet "refs/remotes/origin/$UPSTREAM_BRANCH" >/dev/null \
  || die "$FM has no origin/$UPSTREAM_BRANCH to build the overlay from"

# Refuse to touch work in progress. A crewmate mid-task, or the captain editing
# FirstMate by hand, both look like this, and neither should lose changes to an
# installer re-run.
if [ -n "$(git -C "$FM" status --porcelain)" ]; then
  warn "FirstMate has uncommitted changes; leaving it alone. Commit or stash, then re-run this script."
  exit 0
fi

CURRENT="$(git -C "$FM" symbolic-ref --quiet --short HEAD || echo '(detached)')"
case "$CURRENT" in
  "$UPSTREAM_BRANCH"|"$OVERLAY_BRANCH") ;;
  *)
    warn "FirstMate is on '$CURRENT', not '$UPSTREAM_BRANCH' or '$OVERLAY_BRANCH'; leaving it alone."
    exit 0
    ;;
esac

# Only ever rewrite a branch whose whole history is upstream plus this series.
# Anything else is somebody's work sitting under a name we happen to want.
if git -C "$FM" rev-parse --verify --quiet "refs/heads/$OVERLAY_BRANCH" >/dev/null; then
  extra=$(git -C "$FM" rev-list --count "origin/$UPSTREAM_BRANCH..$OVERLAY_BRANCH")
  if [ "$extra" -gt "${#SERIES[@]}" ]; then
    warn "$OVERLAY_BRANCH carries $extra commits beyond origin/$UPSTREAM_BRANCH but the series is ${#SERIES[@]}; refusing to rewrite it."
    exit 0
  fi
fi

log "fetching upstream FirstMate"
git -C "$FM" fetch --quiet origin "$UPSTREAM_BRANCH" || warn "could not fetch origin/$UPSTREAM_BRANCH; replaying onto the cached ref"

# Keep local main tracking upstream so a captain who checks it out is current.
# After the first run HEAD is the overlay branch, so main is updated by ref
# rather than by merge; both paths are fast-forward only.
if [ "$CURRENT" = "$UPSTREAM_BRANCH" ]; then
  git -C "$FM" merge --quiet --ff-only "origin/$UPSTREAM_BRANCH" \
    || warn "could not fast-forward $UPSTREAM_BRANCH; the overlay still builds from origin/$UPSTREAM_BRANCH"
elif git -C "$FM" merge-base --is-ancestor "$UPSTREAM_BRANCH" "origin/$UPSTREAM_BRANCH" 2>/dev/null; then
  git -C "$FM" update-ref "refs/heads/$UPSTREAM_BRANCH" "refs/remotes/origin/$UPSTREAM_BRANCH"
fi

BASE="$(git -C "$FM" rev-parse --short "origin/$UPSTREAM_BRANCH")"
log "rebuilding $OVERLAY_BRANCH from origin/$UPSTREAM_BRANCH ($BASE)"

# An interrupted earlier run can leave an am session behind; it would otherwise
# make every later run fail with a confusing "previous rebase directory" error.
git -C "$FM" am --abort >/dev/null 2>&1 || true
git -C "$FM" checkout --quiet -B "$OVERLAY_BRANCH" "origin/$UPSTREAM_BRANCH"

# --3way so a patch still lands when upstream has moved the surrounding lines.
# It resolves against blobs recorded in the patch, which a full clone has.
if git -C "$FM" am --3way --quiet "${SERIES[@]}"; then
  log "applied ${#SERIES[@]} jcode commits onto $BASE"
else
  FAILED="$(git -C "$FM" am --show-current-patch=raw 2>/dev/null | sed -n 's/^Subject: \[PATCH[^]]*\] //p' | head -1)"
  git -C "$FM" am --abort >/dev/null 2>&1 || true
  git -C "$FM" checkout --quiet "$UPSTREAM_BRANCH" 2>/dev/null || true
  git -C "$FM" branch -D "$OVERLAY_BRANCH" >/dev/null 2>&1 || true
  die "the jcode overlay no longer applies to FirstMate $BASE${FAILED:+ (first conflict: $FAILED)}.
       FirstMate is back on $UPSTREAM_BRANCH and unmodified; the jcode harness is not installed.
       Refresh firstmate/patches/ in kunfig against current upstream, then re-run this script."
fi

# The overlay is only real if the files it exists to add are actually there.
for f in bin/fm-jcode-lifecycle-hook.sh bin/fm-turnend-guard-jcode.sh bin/fm-sessionstart-nudge-jcode.sh; do
  [ -f "$FM/$f" ] || die "overlay applied but $f is missing; the patch series is inconsistent"
done
chmod +x "$FM"/bin/fm-*jcode*.sh

log "jcode is now a verified FirstMate harness on branch $OVERLAY_BRANCH"
