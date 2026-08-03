#!/usr/bin/env bash
# RAL compiler stage: Task-IR GATE.
#
# Classifies an incoming task into a canonical bucket using the confidence-gated
# two-family keyword scorer validated in RAL Trials 06 (express) and 07 (commander.js),
# then serves that bucket's cached RECEIPT facts instead of paying for a model call.
#
# The scoring logic is a faithful port of the trials' `ir_extract_v2.sh` /
# `ir_extract_commander.sh`; only the bucket vocabulary is data-driven here instead of
# hardcoded per repo. The three properties that are ported verbatim and MUST NOT be
# retuned for a hit-rate gain:
#   1. two independent keyword families (topic + action/context), score = 0|1|2
#   2. confidence gate at score >= 2; anything below is `unmatched`
#   3. an exact top-score tie is broken by static specificity rank, never by scan order
#
# Below the threshold this stage never guesses. It reports no match so the caller pays
# for a fresh call rather than risk serving a wrong cached answer. That fallback is the
# safety property the trials' 0% false-match result depends on.
#
# Zero LLM calls, fully deterministic.
#
# Usage:
#   ral_ir_gate.sh [--verbose] <task-text> <receipt.json>
#       GATE hit  -> prints the bucket's cached facts (one per line), exit 0
#       GATE miss -> prints nothing on stdout, exit 1 (caller must compile/answer normally)
#
#   ral_ir_gate.sh --ir <task-text> <receipt.json>
#       always prints `target=<bucket> confidence=<high|none> score=<n>`
#       exit 0 when confidence=high, exit 1 when unmatched
#       (classification only - ignores whether that bucket has cached facts; used by
#        ral_compile.sh to decide which bucket a freshly answered task files under)
#
# RECEIPT shape (extends the Trial 03 index-pack receipt):
#   {
#     "files_touched": [...],
#     "facts": [...],
#     "bucket_vocab": { "<bucket>": {"topic": "<ERE>", "action": "<ERE>", "rank": <int>} },
#     "buckets":      { "<bucket>": ["<cached fact>", ...] }
#   }
# `bucket_vocab` is the hand-authored (per repo) keyword vocabulary; `buckets` is the
# cached-fact store that grows as tasks get answered.

set -euo pipefail

MODE=serve
VERBOSE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --ir) MODE=ir; shift ;;
    --verbose) VERBOSE=1; shift ;;
    --help|-h) sed -n '2,45p' "$0"; exit 0 ;;
    --) shift; break ;;
    -*) echo "ral_ir_gate.sh: unknown option: $1" >&2; exit 2 ;;
    *) break ;;
  esac
done

if [ $# -ne 2 ]; then
  echo "usage: ral_ir_gate.sh [--ir] [--verbose] <task-text> <receipt.json>" >&2
  exit 2
fi

TASK_RAW="$1"
RECEIPT="$2"

if [ ! -r "$RECEIPT" ]; then
  echo "ral_ir_gate.sh: receipt not readable: $RECEIPT" >&2
  exit 2
fi
if ! jq -e . "$RECEIPT" >/dev/null 2>&1; then
  echo "ral_ir_gate.sh: receipt is not valid JSON: $RECEIPT" >&2
  exit 2
fi

TASK="$(printf '%s' "$TASK_RAW" | tr '[:upper:]' '[:lower:]')"

# One keyword family hit -> 1, miss -> 0. Same primitive as the trial extractors.
m() {
  if printf '%s' "$TASK" | grep -qE "$1"; then echo 1; else echo 0; fi
}

# Load the bucket vocabulary as four raw lines per bucket. Deliberately NOT @tsv/@csv:
# those escape backslashes, which would silently turn a `\b` word boundary into a
# literal backslash-b and quietly change every score. Raw lines round-trip the regexes
# byte-for-byte; a newline inside any field is rejected below instead.
VOCAB="$(jq -r '
  (.bucket_vocab // {}) | to_entries[]
  | [.key, (.value.topic // ""), (.value.action // ""), ((.value.rank // 0) | tostring)]
  | if any(.[]; test("\n")) then error("bucket_vocab fields must not contain newlines") else . end
  | .[]
' "$RECEIPT")"

if [ -z "$VOCAB" ]; then
  # No vocabulary authored for this repo yet: nothing can clear the gate. Fall back.
  [ "$VERBOSE" -eq 1 ] && echo "ral_ir_gate: receipt has no bucket_vocab; GATE miss" >&2
  if [ "$MODE" = ir ]; then echo "target=unmatched confidence=none score=-1"; fi
  exit 1
fi

declare -A SCORES=()
declare -A RANK=()
declare -A SEEN_RANK=()

while IFS= read -r name && IFS= read -r topic && IFS= read -r action && IFS= read -r rank; do
  [ -z "$name" ] && continue
  if [ -z "$topic" ] || [ -z "$action" ]; then
    echo "ral_ir_gate.sh: bucket '$name' must define both a topic and an action family" >&2
    exit 2
  fi
  if ! printf '%s' "$rank" | grep -qE '^-?[0-9]+$'; then
    echo "ral_ir_gate.sh: bucket '$name' has a non-integer rank: $rank" >&2
    exit 2
  fi
  # Unique ranks are what make the tie-break deterministic and scan-order independent.
  if [ -n "${SEEN_RANK[$rank]:-}" ]; then
    echo "ral_ir_gate.sh: buckets '${SEEN_RANK[$rank]}' and '$name' share rank $rank; ranks must be unique" >&2
    exit 2
  fi
  SEEN_RANK[$rank]="$name"
  RANK[$name]="$rank"
  SCORES[$name]=$(( $(m "$topic") + $(m "$action") ))
done <<< "$VOCAB"

best=""
bestscore=-1
for k in "${!SCORES[@]}"; do
  s=${SCORES[$k]}
  if [ "$s" -gt "$bestscore" ]; then
    bestscore=$s; best=$k
  elif [ "$s" -eq "$bestscore" ] && [ -n "$best" ] && [ "${RANK[$k]}" -gt "${RANK[$best]}" ]; then
    best=$k
  fi
done

# The confidence gate. Below two independent families, refuse to name a bucket at all.
if [ "$bestscore" -lt 2 ]; then
  best=unmatched
  confidence=none
else
  confidence=high
fi

if [ "$MODE" = ir ]; then
  echo "target=${best} confidence=${confidence} score=${bestscore}"
  [ "$confidence" = high ] && exit 0 || exit 1
fi

if [ "$confidence" != high ]; then
  [ "$VERBOSE" -eq 1 ] && echo "ral_ir_gate: score=${bestscore} below threshold; GATE miss (fresh call)" >&2
  exit 1
fi

FACTS="$(jq -r --arg b "$best" '(.buckets[$b] // []) | .[]' "$RECEIPT")"
if [ -z "$FACTS" ]; then
  # Confident about the bucket, but nothing cached under it yet: still a miss. The gate
  # only ever serves a fact that was actually established by a prior answered task.
  [ "$VERBOSE" -eq 1 ] && echo "ral_ir_gate: bucket=${best} has no cached facts; GATE miss (fresh call)" >&2
  exit 1
fi

[ "$VERBOSE" -eq 1 ] && echo "ral_ir_gate: GATE hit bucket=${best} score=${bestscore}" >&2
printf '%s\n' "$FACTS"
exit 0
