#!/usr/bin/env bash
# Prove the conformance suite can actually fail.
#
#   firstmate/harness-registry/conformance-negative.test.sh
#
# Every case below breaks the registry the way a careless new harness entry
# would, runs the real suite against the broken copy, and asserts it exits
# non-zero. Without this, a suite that silently degraded to "30 passed" on an
# empty registry would look exactly like a healthy one.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUITE="$HERE/conformance.test.sh"
REGISTRY="$HERE/registry.json"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0 fail=0

# The mutations are checked against the SHAPE and CONSUMER layers only, so the
# fidelity layer is pointed at a directory with no FirstMate checkout: a broken
# registry must be rejected on its own terms, not because a cross-check noticed.
run_broken() {  # <name> <jq-mutation>
  local name=$1 mutation=$2 out
  jq "$mutation" "$REGISTRY" > "$TMP/registry.json" || { printf '  FAIL %s (mutation is not valid jq)\n' "$name"; fail=$((fail + 1)); return; }
  out=$(FM_HARNESS_REGISTRY="$TMP/registry.json" FM_CHECKOUT="$TMP/no-such-checkout" bash "$SUITE" 2>&1)
  if [ $? -eq 0 ]; then
    fail=$((fail + 1))
    printf '  FAIL %s\n     the suite passed a registry that should be rejected\n' "$name"
    printf '%s\n' "$out" | sed 's/^/       /'
  else
    pass=$((pass + 1))
    printf '  ok   %s\n' "$name"
  fi
}

# The control. Without it a mutation could "pass" this file for a reason that
# has nothing to do with the mutation, and every case below would be theatre.
echo "control (the unmutated registry must be accepted under the same conditions)"
if FM_HARNESS_REGISTRY="$REGISTRY" FM_CHECKOUT="$TMP/no-such-checkout" bash "$SUITE" >"$TMP/control.log" 2>&1; then
  pass=$((pass + 1)); printf '  ok   unmutated registry passes with no FirstMate checkout\n'
else
  fail=$((fail + 1))
  printf '  FAIL unmutated registry passes with no FirstMate checkout\n'
  sed 's/^/       /' "$TMP/control.log"
fi

echo
echo "negative cases (each must be rejected)"

run_broken "a harness with no launch template" \
  '(.harnesses[] | select(.name == "jcode") | .spawn.launch_template) = ""'

run_broken "a harness with no tmux liveness glob" \
  '(.harnesses[] | select(.name == "jcode") | .tmux_liveness.comm_globs) = []'

run_broken "a harness with no session-lock ancestry fragment" \
  '(.harnesses[] | select(.name == "jcode") | .session_lock.ancestry_re_fragment) = ""'

run_broken "a harness with no detection signal at all" \
  '(.harnesses[] | select(.name == "jcode") | .detection) = {env_markers: [], hook_env_marker: null, ancestry_comm: []}'

run_broken "a semantic busy source with no idle event" \
  '(.harnesses[] | select(.name == "jcode") | .busy.idle_events) = []'

run_broken "post-launch brief delivery with no delivery confirmation" \
  '(.harnesses[] | select(.name == "jcode") | .spawn.delivery_confirm) = null'

run_broken "an effort flag with no accepted values" \
  '(.harnesses[] | select(.name == "claude") | .launch_axes.effort_values) = []'

run_broken "effort values with no effort flag" \
  '(.harnesses[] | select(.name == "kimi") | .launch_axes.effort_values) = ["high"]'

run_broken "an effort value outside the shared vocabulary" \
  '(.harnesses[] | select(.name == "claude") | .launch_axes.effort_values) += ["turbo"]'

run_broken "an unanchored empty-composer pattern" \
  '(.harnesses[] | select(.name == "jcode") | .composer_idle_re) = "[0-9]+>"'

run_broken "a primary-capable harness with no supervision protocol" \
  '(.harnesses[] | select(.name == "jcode") | .primary.supervision) = null'

run_broken "an unknown busy strategy" \
  '(.harnesses[] | select(.name == "jcode") | .busy.kind) = "vibes"'

run_broken "an unknown brief-delivery strategy" \
  '(.harnesses[] | select(.name == "jcode") | .spawn.brief_delivery) = "telepathy"'

run_broken "a duplicate harness name" \
  '.harnesses += [.harnesses[0]]'

run_broken "a dropped required field" \
  '(.harnesses[] | select(.name == "jcode")) |= del(.lifecycle.exit_command)'

run_broken "a registry-vs-adapter drift in the jcode launch template" \
  '(.harnesses[] | select(.name == "jcode") | .spawn.launch_template) = "jcode --yolo"'

echo
printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
