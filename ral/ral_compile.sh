#!/usr/bin/env bash
# RAL v0 prompt compiler: task + RECEIPT -> either a served cached answer or a compiled
# prompt. Ports the Trial 03 SCOPE/GATE/RECEIPT templating and replaces its freeform
# "if the RECEIPT already answers this, answer directly" instruction with the
# deterministic Task-IR check in ral_ir_gate.sh.
#
# Per-task order of operations (RAL v0 integration plan):
#   1. the repo's static index pack seeds the RECEIPT (Trial 03; build_index.sh, unchanged)
#   2. this stage extracts the task's IR and consults the GATE
#   3. GATE hit  -> serve the bucket's cached fact(s), no model call, $0 marginal cost
#   4. GATE miss -> compile the normal SCOPE+RECEIPT prompt; once the caller has a real
#                   answer, `--file-answer` files its FACT:/FILES: lines back into the
#                   RECEIPT under the bucket the extractor identified, so bucket coverage
#                   grows from answered tasks instead of being hand-authored up front.
#
# Usage:
#   ral_compile.sh <task-text> <receipt.json>
#       exit 0  -> stdout is the compiled prompt; caller must make the model call
#       exit 10 -> GATE hit: stdout is the served answer; caller MUST skip the model call
#       exit 2  -> usage/receipt error
#
#   ral_compile.sh --file-answer <task-text> <receipt.json> <answer-file>
#       Files the answer's `FACT:` / `FILES:` lines into the RECEIPT: into the global
#       facts/files_touched lists (Trial 03 behavior) and, when the task's IR cleared the
#       confidence gate, into `buckets[<target>]` so the next paraphrase of it is a hit.
#       Prints the bucket it filed under (or `unmatched`) on stdout.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="$DIR/ral_ir_gate.sh"

MODE=compile
case "${1:-}" in
  --file-answer) MODE=file; shift ;;
  --help|-h) sed -n '2,30p' "$0"; exit 0 ;;
esac

if [ "$MODE" = compile ] && [ $# -ne 2 ]; then
  echo "usage: ral_compile.sh <task-text> <receipt.json>" >&2; exit 2
fi
if [ "$MODE" = file ] && [ $# -ne 3 ]; then
  echo "usage: ral_compile.sh --file-answer <task-text> <receipt.json> <answer-file>" >&2; exit 2
fi

TASK="$1"
RECEIPT="$2"

if [ ! -r "$RECEIPT" ]; then
  echo "ral_compile.sh: receipt not readable: $RECEIPT" >&2; exit 2
fi

if [ "$MODE" = file ]; then
  ANSWER_FILE="$3"
  if [ ! -r "$ANSWER_FILE" ]; then
    echo "ral_compile.sh: answer file not readable: $ANSWER_FILE" >&2; exit 2
  fi

  NEWFACT="$(grep -m1 '^FACT:' "$ANSWER_FILE" | sed 's/^FACT:[[:space:]]*//' || true)"
  NEWFILES="$(grep -m1 '^FILES:' "$ANSWER_FILE" \
    | sed 's/^FILES:[[:space:]]*//' \
    | tr ',' '\n' \
    | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' \
    | grep -v '^$' || true)"
  FILES_JSON="$(printf '%s' "$NEWFILES" | jq -R . | jq -s 'map(select(. != ""))')"

  # Classify the answered task after the fact; only a confident bucket gets cached, so a
  # low-signal task can never poison a bucket with an answer that was not really about it.
  BUCKET=unmatched
  if IR="$("$GATE" --ir "$TASK" "$RECEIPT")"; then
    BUCKET="${IR#target=}"; BUCKET="${BUCKET%% *}"
  fi

  TMP="$(mktemp "${RECEIPT}.XXXXXX")"
  jq --arg fact "$NEWFACT" \
     --arg bucket "$BUCKET" \
     --argjson newfiles "$FILES_JSON" '
     .files_touched = ((.files_touched // []) + $newfiles | unique)
     | .facts = (if $fact != "" then ((.facts // []) + [$fact] | unique) else (.facts // []) end)
     | .buckets = (.buckets // {})
     | (if $fact != "" and $bucket != "unmatched"
        then .buckets[$bucket] = ((.buckets[$bucket] // []) + [$fact] | unique)
        else . end)
     ' "$RECEIPT" > "$TMP"
  mv "$TMP" "$RECEIPT"
  echo "$BUCKET"
  exit 0
fi

# --- compile mode: GATE first ---------------------------------------------------------
if SERVED="$("$GATE" "$TASK" "$RECEIPT")"; then
  printf '%s\n' "$SERVED"
  exit 10
fi

FILES=$(jq -r '(.files_touched // []) | join(", ")' "$RECEIPT")
FACTS=$(jq -r '(.facts // [])[]' "$RECEIPT" | sed 's/^/- /')

cat <<EOF
SCOPE: this repo only (already cloned locally, do not fetch network).
GATE: the RECEIPT below was checked deterministically and does not already answer this
task, so it needs real work; use the RECEIPT as established context rather than
re-establishing it.
RECEIPT (facts established by prior tasks in this session):
files already known relevant: ${FILES:-none yet}
${FACTS:-no prior facts}

TASK: ${TASK}

Answer concisely. End your answer with a line "FILES: <comma-separated repo-relative
file paths you relied on>" and a line "FACT: <one-sentence reusable fact for future
related tasks>".
EOF
