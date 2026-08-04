#!/usr/bin/env bash
# Every test for the FirstMate overlay and harness registry.
#
#   firstmate/run-tests.sh
#
# Bash syntax first, then the suites. Anything that needs a FirstMate checkout
# skips rather than fails when none is reachable, so this is safe to run on a
# machine that has never installed FirstMate.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
rc=0

echo "== bash syntax =="
while IFS= read -r f; do
  if bash -n "$f" 2>/dev/null; then
    printf '  ok   %s\n' "${f#$ROOT/}"
  else
    printf '  FAIL %s\n' "${f#$ROOT/}"
    bash -n "$f"
    rc=1
  fi
done < <(find "$ROOT" -name '*.sh' -not -path '*/.git/*' | sort)

echo
echo "== registry JSON =="
if jq -e . "$HERE/harness-registry/registry.json" >/dev/null 2>&1; then
  printf '  ok   firstmate/harness-registry/registry.json parses\n'
else
  printf '  FAIL firstmate/harness-registry/registry.json does not parse\n'
  rc=1
fi

for suite in \
  "$HERE/harness-registry/conformance.test.sh" \
  "$HERE/harness-registry/conformance-negative.test.sh" \
  "$HERE/overlay.test.sh"
do
  echo
  echo "== ${suite#$ROOT/} =="
  bash "$suite" || rc=1
done

echo
if [ "$rc" -eq 0 ]; then echo "all suites passed"; else echo "SOME SUITES FAILED"; fi
exit "$rc"
