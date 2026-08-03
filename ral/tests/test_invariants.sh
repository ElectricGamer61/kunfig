#!/usr/bin/env bash
# Unit-level checks on the GATE's safety invariants and on ral_compile.sh's wiring.
# Zero LLM calls, no API key, no network.

set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="$DIR/../ral_ir_gate.sh"
COMPILE="$DIR/../ral_compile.sh"
FIX="$DIR/fixtures"
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT

RC=0
pass() { printf '  PASS  %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; RC=1; }

check() { # check <desc> <expected-rc> <actual-rc>
  if [ "$2" -eq "$3" ]; then pass "$1"; else fail "$1 (expected rc=$2, got rc=$3)"; fi
}

echo "== gate invariants =="

# 1. Ambiguity falls back rather than guessing: one keyword family is never enough.
out="$("$GATE" --ir "routing" "$FIX/receipt_express.json")"; rc=$?
[ "$out" = "target=unmatched confidence=none score=1" ] \
  && pass "single-family match scores 1 and reports unmatched" \
  || fail "single-family match reported: $out"
check "single-family match exits non-zero" 1 "$rc"

# 2. Zero-signal task falls back.
out="$("$GATE" --ir "what is the airspeed velocity of an unladen swallow" "$FIX/receipt_express.json")"
case "$out" in
  "target=unmatched confidence=none"*) pass "off-topic task reports unmatched" ;;
  *) fail "off-topic task reported: $out" ;;
esac

# 3. Below threshold, the serve path prints nothing at all on stdout.
served="$("$GATE" "routing" "$FIX/receipt_express.json" 2>/dev/null)"; rc=$?
[ -z "$served" ] && pass "sub-threshold serve prints nothing on stdout" \
  || fail "sub-threshold serve printed: $served"
check "sub-threshold serve exits non-zero" 1 "$rc"

# 4. A confident bucket with no cached facts is still a miss - the gate only ever serves
#    a fact a prior answered task actually established.
jq '.buckets.routing_internals = []' "$FIX/receipt_express.json" > "$TMPD/empty_bucket.json"
served="$("$GATE" "Which module in this repo actually handles route dispatch?" "$TMPD/empty_bucket.json")"; rc=$?
[ -z "$served" ] && pass "confident-but-uncached bucket serves nothing" \
  || fail "confident-but-uncached bucket served: $served"
check "confident-but-uncached bucket exits non-zero" 1 "$rc"
out="$("$GATE" --ir "Which module in this repo actually handles route dispatch?" "$TMPD/empty_bucket.json")"
[ "$out" = "target=routing_internals confidence=high score=2" ] \
  && pass "--ir still classifies a bucket that has no cached facts" \
  || fail "--ir on uncached bucket reported: $out"

# 5. A receipt with no vocabulary can never fire the gate.
jq 'del(.bucket_vocab)' "$FIX/receipt_express.json" > "$TMPD/no_vocab.json"
served="$("$GATE" "Which module in this repo actually handles route dispatch?" "$TMPD/no_vocab.json")"; rc=$?
[ -z "$served" ] && check "receipt without bucket_vocab always misses" 1 "$rc" \
  || fail "receipt without bucket_vocab served: $served"

# 6. Tie-break is by specificity rank, not scan order: run a genuine two-bucket tie many
#    times and require a single stable answer. "smallest patch to add a HEAD shortcut
#    method to the router" scores 2 for both head_shortcut_diff and routing_internals.
TIE_TASK="Give me the smallest patch to add a HEAD convenience method to the router in this repo."
tie_out="$(for _ in $(seq 1 15); do "$GATE" --ir "$TIE_TASK" "$FIX/receipt_express.json"; done | sort -u)"
[ "$(printf '%s\n' "$tie_out" | wc -l)" -eq 1 ] \
  && pass "tie-break is deterministic across repeated runs" \
  || fail "tie-break varied across runs: $tie_out"
[ "$tie_out" = "target=head_shortcut_diff confidence=high score=2" ] \
  && pass "tie-break selects the more specific bucket" \
  || fail "tie-break selected: $tie_out"

# 7. Duplicate specificity ranks would make the tie-break order-dependent: refuse.
jq '.bucket_vocab.middleware.rank = 0' "$FIX/receipt_express.json" > "$TMPD/dup_rank.json"
"$GATE" --ir "anything" "$TMPD/dup_rank.json" >/dev/null 2>&1; rc=$?
check "duplicate bucket ranks are rejected" 2 "$rc"

# 8. A malformed receipt is an error, never a silent hit.
echo 'not json' > "$TMPD/bad.json"
"$GATE" "Which module in this repo actually handles route dispatch?" "$TMPD/bad.json" >/dev/null 2>&1; rc=$?
check "invalid receipt JSON is a hard error" 2 "$rc"

echo
echo "== ral_compile.sh wiring =="

cp "$FIX/receipt_express.json" "$TMPD/receipt.json"

# 9. GATE hit short-circuits with exit 10 and the cached fact on stdout.
out="$("$COMPILE" "Which module in this repo actually handles route dispatch?" "$TMPD/receipt.json")"; rc=$?
check "gate hit exits 10 (caller skips the model call)" 10 "$rc"
case "$out" in
  *"external \`router\` npm dependency"*) pass "gate hit serves the bucket's cached fact" ;;
  *) fail "gate hit served: $out" ;;
esac
case "$out" in *"TASK:"*) fail "gate hit leaked a compiled prompt" ;; *) pass "gate hit emits no prompt" ;; esac

# 10. GATE miss compiles the normal SCOPE/RECEIPT prompt.
MISS_TASK="How is this repo's version number bumped for releases?"
out="$("$COMPILE" "$MISS_TASK" "$TMPD/receipt.json")"; rc=$?
check "gate miss exits 0 (caller makes the model call)" 0 "$rc"
case "$out" in
  *"SCOPE:"*"RECEIPT"*"TASK: $MISS_TASK"*) pass "gate miss compiles the SCOPE/RECEIPT prompt" ;;
  *) fail "gate miss compiled unexpected prompt" ;;
esac

# 11. Filing an answer grows bucket coverage: a task whose bucket had no cached facts
#     becomes a hit for its paraphrases afterwards.
jq '.buckets.middleware = []' "$FIX/receipt_express.json" > "$TMPD/grow.json"
"$COMPILE" "Where are middleware functions registered in this codebase?" "$TMPD/grow.json" >/dev/null; rc=$?
check "uncached middleware bucket starts as a miss" 0 "$rc"
cat > "$TMPD/answer.txt" <<'EOF'
Middleware registration surfaces are declared in lib/express.js and lib/application.js.
FILES: lib/express.js, lib/application.js
FACT: Middleware registration surfaces live in lib/express.js and lib/application.js as thin proxies onto the external router package.
EOF
filed="$("$COMPILE" --file-answer "Where are middleware functions registered in this codebase?" "$TMPD/grow.json" "$TMPD/answer.txt")"
[ "$filed" = middleware ] && pass "answer filed under the extracted bucket" || fail "answer filed under: $filed"
served="$("$GATE" "Which files define middleware hooks here?" "$TMPD/grow.json")"; rc=$?
check "a paraphrase of the filed task is now a gate hit" 0 "$rc"
case "$served" in
  *"thin proxies onto the external router package"*) pass "the newly filed fact is what gets served" ;;
  *) fail "served: $served" ;;
esac
n="$(jq -r '.files_touched | length' "$TMPD/grow.json")"
[ "$n" -ge 6 ] && pass "FILES: line merged into files_touched" || fail "files_touched has $n entries"

# 12. A low-confidence answer must never be cached under a bucket - that is how a wrong
#     cached answer would get served later.
cp "$FIX/receipt_express.json" "$TMPD/nopoison.json"
before="$(jq -c '.buckets' "$TMPD/nopoison.json")"
cat > "$TMPD/answer2.txt" <<'EOF'
FILES: package.json
FACT: The version is bumped by npm version during release.
EOF
filed="$("$COMPILE" --file-answer "How is this repo's version number bumped for releases?" "$TMPD/nopoison.json" "$TMPD/answer2.txt")"
[ "$filed" = unmatched ] && pass "low-confidence answer reports unmatched" || fail "low-confidence answer filed under: $filed"
after="$(jq -c '.buckets' "$TMPD/nopoison.json")"
[ "$before" = "$after" ] && pass "low-confidence answer never touches any bucket" || fail "buckets changed on a low-confidence answer"
jq -e '.facts | index("The version is bumped by npm version during release.")' "$TMPD/nopoison.json" >/dev/null \
  && pass "low-confidence answer still lands in the global facts list" \
  || fail "low-confidence answer lost from global facts"

echo
[ "$RC" -eq 0 ] && echo "invariants: ALL PASS" || echo "invariants: FAILURES"
exit "$RC"
