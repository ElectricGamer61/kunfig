#!/usr/bin/env bash
# Tests for the jcode overlay: the patch series itself, and applying it.
#
#   firstmate/overlay.test.sh
#
# The series checks always run. The end-to-end apply needs a FirstMate checkout
# to replay onto, so it builds a throwaway clone pinned at that checkout's
# origin/main - never touching the checkout itself - and skips when none is
# reachable. Point FM_CHECKOUT elsewhere to override.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCHES="$HERE/patches"
OVERLAY="$HERE/apply-overlay.sh"
FM_CHECKOUT="${FM_CHECKOUT:-${FM_HOME:-$HOME/kun-agent-workspace}}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0 fail=0 skip=0
ok()   { pass=$((pass + 1)); printf '  ok   %s\n' "$1"; }
bad()  { fail=$((fail + 1)); printf '  FAIL %s\n     %s\n' "$1" "${2:-}"; }
note() { skip=$((skip + 1)); printf '  skip %s (%s)\n' "$1" "$2"; }
check(){ if [ -z "$2" ]; then ok "$1"; else bad "$1" "$2"; fi; }

echo "1. patch series"

shopt -s nullglob
SERIES=("$PATCHES"/*.patch)
shopt -u nullglob
check "the series is not empty" \
  "$([ ${#SERIES[@]} -gt 0 ] || echo "no patches in $PATCHES")"
[ ${#SERIES[@]} -gt 0 ] || { printf '\n%d passed, %d failed, %d skipped\n' "$pass" "$fail" "$skip"; exit 1; }

n=0
gaps=''
for p in "${SERIES[@]}"; do
  n=$((n + 1))
  expected=$(printf '%04d' "$n")
  case "$(basename "$p")" in "$expected"-*) ;; *) gaps="$gaps $(basename "$p")" ;; esac
done
check "the series is contiguous from 0001" "${gaps:+out of sequence:$gaps}"

malformed=''
for p in "${SERIES[@]}"; do
  grep -q '^Subject: \[PATCH' "$p" || malformed="$malformed $(basename "$p"):no-subject"
  grep -q '^diff --git ' "$p" || malformed="$malformed $(basename "$p"):no-diff"
  grep -q '^From [0-9a-f]\{40\} ' "$p" || malformed="$malformed $(basename "$p"):no-from-line"
done
check "every patch is a mail-formatted patch with a diff" "${malformed:+$malformed}"

check "no patch carries CRLF line endings" \
  "$(grep -lU $'\r' "${SERIES[@]}" 2>/dev/null | tr '\n' ' ')"

# The three files the overlay exists to add. If a refresh of the series ever
# drops one, the installer's post-apply check would catch it on a real machine;
# this catches it in the repo.
for f in bin/fm-jcode-lifecycle-hook.sh bin/fm-turnend-guard-jcode.sh bin/fm-sessionstart-nudge-jcode.sh; do
  check "the series creates $f" \
    "$(grep -qF "new file mode" -A0 /dev/null; grep -qF "+++ b/$f" "${SERIES[@]}" || echo "no patch adds $f")"
done

echo
echo "2. applying the overlay"

if ! git -C "$FM_CHECKOUT" rev-parse --verify --quiet refs/remotes/origin/main >/dev/null 2>&1; then
  note "end-to-end apply" "no FirstMate checkout with origin/main at $FM_CHECKOUT"
else
  BASE=$(git -C "$FM_CHECKOUT" rev-parse refs/remotes/origin/main)
  CLONE="$TMP/firstmate"
  git init --quiet "$CLONE"
  git -C "$CLONE" config user.email overlay-test@kunfig.invalid
  git -C "$CLONE" config user.name 'kunfig overlay test'
  # Point origin at the reference checkout only long enough to copy the upstream
  # ref, then break it: apply-overlay.sh must replay onto that cached ref, and a
  # live fetch would drag in the reference's own local commits.
  git -C "$CLONE" remote add origin "$FM_CHECKOUT"
  git -C "$CLONE" fetch --quiet origin "refs/remotes/origin/main:refs/remotes/origin/main"
  git -C "$CLONE" remote set-url origin "$TMP/no-such-remote"
  git -C "$CLONE" checkout --quiet -b main "$BASE"

  check "the scratch clone starts without the jcode adapter" \
    "$([ ! -e "$CLONE/bin/fm-jcode-lifecycle-hook.sh" ] || echo 'the base already has it, so this proves nothing')"

  if out=$(bash "$OVERLAY" "$CLONE" 2>&1); then
    ok "apply-overlay.sh applies the series"
    check "the lifecycle hook lands" \
      "$([ -x "$CLONE/bin/fm-jcode-lifecycle-hook.sh" ] || echo 'missing or not executable')"
    check "the primary turn-end guard lands" \
      "$([ -x "$CLONE/bin/fm-turnend-guard-jcode.sh" ] || echo 'missing or not executable')"
    check "the session-start nudge lands" \
      "$([ -x "$CLONE/bin/fm-sessionstart-nudge-jcode.sh" ] || echo 'missing or not executable')"
    check "fm-session-lock-lib.sh knows jcode" \
      "$(grep -q 'FM_HARNESS_RE=.*jcode' "$CLONE/bin/fm-session-lock-lib.sh" || echo 'FM_HARNESS_RE has no jcode')"
    check "fm-spawn.sh gained a jcode launch template" \
      "$(grep -q 'jcode) printf' "$CLONE/bin/fm-spawn.sh" || echo 'no jcode case in launch_template')"
    check "the overlay branch is checked out" \
      "$([ "$(git -C "$CLONE" symbolic-ref --short HEAD)" = kunfig/jcode-harness ] || echo "HEAD is $(git -C "$CLONE" symbolic-ref --short HEAD)")"
    check "the overlay is exactly the series on top of upstream" \
      "$([ "$(git -C "$CLONE" rev-list --count "$BASE"..HEAD)" = "${#SERIES[@]}" ] || echo "expected ${#SERIES[@]} commits, got $(git -C "$CLONE" rev-list --count "$BASE"..HEAD)")"
    check "the working tree is clean afterwards" \
      "$(git -C "$CLONE" status --porcelain | head -3 | tr '\n' ' ')"

    # The strongest check available: FirstMate's own jcode suites, run against
    # the overlay as it just landed on current upstream. This is what catches a
    # refresh that applies cleanly and is still broken.
    for suite in fm-jcode-harness fm-jcode-primary; do
      if [ -f "$CLONE/tests/$suite.test.sh" ]; then
        if suite_out=$(cd "$CLONE" && timeout 900 bash "tests/$suite.test.sh" 2>&1); then
          ok "FirstMate's tests/$suite.test.sh passes on the overlay"
        else
          bad "FirstMate's tests/$suite.test.sh passes on the overlay" \
            "$(printf '%s' "$suite_out" | grep -v '^ok ' | head -4 | tr '\n' ' ')"
        fi
      else
        note "tests/$suite.test.sh" "the series does not ship it"
      fi
    done

    # Re-running must be a no-op, not a second stack of commits: install.sh runs
    # this on every install.
    before=$(git -C "$CLONE" rev-parse HEAD)
    if bash "$OVERLAY" "$CLONE" >/dev/null 2>&1; then
      check "re-applying is idempotent" \
        "$([ "$(git -C "$CLONE" rev-list --count "$BASE"..HEAD)" = "${#SERIES[@]}" ] || echo 'the second run stacked more commits')"
      check "re-applying reproduces the same tree" \
        "$([ "$(git -C "$CLONE" rev-parse 'HEAD^{tree}')" = "$(git -C "$CLONE" rev-parse "$before^{tree}")" ] || echo 'the tree changed')"
    else
      bad "re-applying is idempotent" "the second run failed"
    fi

    # A dirty checkout is somebody's work in progress. The installer must leave
    # it alone rather than resetting over it.
    echo 'crewmate work in progress' >> "$CLONE/AGENTS.md"
    dirty_before=$(git -C "$CLONE" rev-parse HEAD)
    bash "$OVERLAY" "$CLONE" >/dev/null 2>&1
    check "a dirty checkout is left untouched" \
      "$( { [ "$(git -C "$CLONE" rev-parse HEAD)" = "$dirty_before" ] \
            && grep -q 'crewmate work in progress' "$CLONE/AGENTS.md"; } || echo 'the local change was destroyed')"
    git -C "$CLONE" checkout --quiet -- AGENTS.md

    # A branch carrying more than the series is somebody else's, whatever it is
    # called.
    git -C "$CLONE" commit --quiet --allow-empty -m 'unrelated local work'
    extra_before=$(git -C "$CLONE" rev-parse HEAD)
    bash "$OVERLAY" "$CLONE" >/dev/null 2>&1
    check "an overlay branch with extra commits is not rewritten" \
      "$([ "$(git -C "$CLONE" rev-parse HEAD)" = "$extra_before" ] || echo 'the extra commit was discarded')"
  else
    bad "apply-overlay.sh applies the series" "$(printf '%s' "$out" | tail -5)"
  fi
fi

echo
printf '%d passed, %d failed, %d skipped\n' "$pass" "$fail" "$skip"
[ "$fail" -eq 0 ]
