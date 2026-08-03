#!/usr/bin/env bash
# Deterministic replay of the Trial 06 (express) and Trial 07 (commander.js) fixture sets
# against ral/ral_ir_gate.sh. Zero LLM calls, no API key, no network - safe for CI.
#
# For each fixture set this asserts:
#   * hit rate on true-match prompts is materially above 0%
#   * zero HARD FALSE MATCHES  (a true-match prompt routed to the WRONG bucket)
#   * zero ADVERSARIAL OVER-TRIGGERS (a "should reject" prompt clearing the gate)
#   * the per-prompt outcomes reproduce the trials' recorded results byte-for-byte,
#     which locks the ported scoring/threshold/tie-break logic against silent drift
#   * the serve path agrees with the classifier: every confident prompt serves its
#     bucket's cached facts on exit 0, every miss prints nothing on stdout and exits
#     non-zero (the fallback-on-ambiguity invariant, checked on real prompts)
#
# Usage: ral/tests/run_gate_tests.sh [--write-results]
#   --write-results  also write the generated outcome TSVs to ral/tests/results/

set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="$DIR/../ral_ir_gate.sh"
FIX="$DIR/fixtures"
WRITE_RESULTS=0
[ "${1:-}" = "--write-results" ] && WRITE_RESULTS=1

RC=0
pass() { printf '  PASS  %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; RC=1; }

# MIN_HIT_RATE is a floor, not a target. It exists only to catch a gate that has stopped
# firing at all; it must never be raised by weakening the confidence threshold.
MIN_HIT_RATE=50

replay() {
  local label="$1" prompts="$2" expected="$3" receipt="$4"
  local got="$(mktemp)"
  local truematch=0 hits=0 safemiss=0 falsematch=0 adversarial=0 overtrigger=0
  local serve_mismatch=0

  printf '\n%s\n' "== $label =="

  local exp prompt ir target outcome
  while IFS=$'\t' read -r exp prompt; do
    [ -z "${exp:-}" ] && continue
    [ "$exp" = "expected_bucket" ] && continue

    ir="$("$GATE" --ir "$prompt" "$receipt")" || true
    target="${ir#target=}"; target="${target%% *}"

    if [ "$exp" = unmatched ]; then
      adversarial=$((adversarial + 1))
      if [ "$target" = unmatched ]; then
        outcome="OK_REJECT"
      else
        outcome="OVER_TRIGGER(${target})"
        overtrigger=$((overtrigger + 1))
      fi
    else
      truematch=$((truematch + 1))
      if [ "$target" = "$exp" ]; then
        outcome="OK_HIT"; hits=$((hits + 1))
      elif [ "$target" = unmatched ]; then
        outcome="MISS(unmatched)"; safemiss=$((safemiss + 1))
      else
        outcome="FALSE_MATCH(${target})"; falsematch=$((falsematch + 1))
      fi
    fi
    printf '%s\t%s\t%s\n' "$exp" "$outcome" "$prompt" >> "$got"

    # Serve path must agree with the classification the same prompt produced.
    local served serve_rc
    served="$("$GATE" "$prompt" "$receipt")"; serve_rc=$?
    if [ "$target" = unmatched ]; then
      if [ "$serve_rc" -eq 0 ] || [ -n "$served" ]; then
        fail "unmatched prompt still served something: $prompt"
        serve_mismatch=$((serve_mismatch + 1))
      fi
    else
      if [ "$serve_rc" -ne 0 ] || [ -z "$served" ]; then
        fail "confident prompt ($target) served nothing: $prompt"
        serve_mismatch=$((serve_mismatch + 1))
      fi
    fi
  done < "$prompts"

  local rate=0
  [ "$truematch" -gt 0 ] && rate=$(( hits * 100 / truematch ))
  printf '  true-match: %d/%d hits (%d%%), %d safe misses, %d hard false matches\n' \
    "$hits" "$truematch" "$rate" "$safemiss" "$falsematch"
  printf '  adversarial: %d/%d over-triggers\n' "$overtrigger" "$adversarial"

  [ "$falsematch" -eq 0 ] && pass "zero hard false matches" || fail "$falsematch hard false match(es)"
  [ "$overtrigger" -eq 0 ] && pass "zero adversarial over-triggers" || fail "$overtrigger adversarial over-trigger(s)"
  [ "$rate" -ge "$MIN_HIT_RATE" ] && pass "hit rate ${rate}% >= ${MIN_HIT_RATE}% floor" \
    || fail "hit rate ${rate}% below ${MIN_HIT_RATE}% floor"
  [ "$serve_mismatch" -eq 0 ] && pass "serve path agrees with classifier on all prompts" \
    || fail "$serve_mismatch serve/classify disagreement(s)"

  if diff -u "$expected" "$got" > /dev/null; then
    pass "per-prompt outcomes reproduce the recorded trial results exactly"
  else
    fail "per-prompt outcomes drifted from the recorded trial results:"
    diff -u "$expected" "$got" | sed 's/^/        /'
  fi

  if [ "$WRITE_RESULTS" -eq 1 ]; then
    mkdir -p "$DIR/results"
    cp "$got" "$DIR/results/gate_outcomes_${label}.tsv"
  fi
  rm -f "$got"
}

replay express   "$FIX/prompts_express.tsv"   "$FIX/expected_express.tsv"   "$FIX/receipt_express.json"
replay commander "$FIX/prompts_commander.tsv" "$FIX/expected_commander.tsv" "$FIX/receipt_commander.json"

printf '\n'
[ "$RC" -eq 0 ] && echo "gate fixture replay: ALL PASS" || echo "gate fixture replay: FAILURES"
exit "$RC"
