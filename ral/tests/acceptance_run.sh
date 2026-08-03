#!/usr/bin/env bash
# ACCEPTANCE RE-RUN - THIS COSTS REAL MONEY. Not part of the deterministic suite.
#
# Replays RAL Trial 02/03's original 8-task set against expressjs/express through the new
# ral/ pipeline (build_index.sh -> ral_compile.sh -> ral_ir_gate.sh) with real `claude -p`
# calls, so cost and answer quality can be compared against Trial 03's recorded numbers
# ($2.250 cumulative through task 8). Same tasks, same --allowed-tools Read,Grep,Glob,
# same sonnet model, same driver shape as the trial's driver_indexed.sh - the only
# difference under test is the Task-IR GATE layered on top of the index pack.
#
# Usage: ral/tests/acceptance_run.sh [--out <dir>] [--model sonnet] [--repo <dir>]
# Writes results.csv, receipt.json and per-task logs to <dir> (default ral/tests/results/acceptance).

set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAL="$DIR/.."
OUTDIR="$DIR/results/acceptance"
MODEL="sonnet"
REPO=""
GATE_ON=1

while [ $# -gt 0 ]; do
  case "$1" in
    # Control arm: seed the receipt with no bucket vocabulary, so the GATE can never fire
    # and the run is a Trial 03 index-pack replica. Run in the same session as the real
    # arm, this is what isolates the GATE's own contribution from environment drift
    # (repo HEAD, CLI version, model pricing) since Trial 03 was recorded.
    --no-gate) GATE_ON=0; shift ;;
    --out) OUTDIR="$2"; shift 2 ;;
    --model) MODEL="$2"; shift 2 ;;
    --repo) REPO="$2"; shift 2 ;;
    --help|-h) sed -n '2,14p' "$0"; exit 0 ;;
    *) echo "acceptance_run.sh: unknown argument: $1" >&2; exit 2 ;;
  esac
done

mkdir -p "$OUTDIR/logs"
# Absolutize: the model call runs from inside the repo clone, so a relative --out would
# resolve its log redirects against the wrong directory and silently lose the run.
OUTDIR="$(cd "$OUTDIR" && pwd)"
if [ -z "$REPO" ]; then
  # Deliberately OUTSIDE this repo: a clone nested under the RAL checkout would inherit
  # this repo's CLAUDE.md/AGENTS.md as ancestor context, contaminating the comparison
  # against Trial 03 (whose clone lived outside) with instructions and tokens that have
  # nothing to do with express.
  REPO="${TMPDIR:-/tmp}/ral-acceptance-express"
  if [ ! -d "$REPO/lib" ]; then
    echo "cloning expressjs/express (shallow)..." >&2
    git clone --depth 1 https://github.com/expressjs/express "$REPO" >/dev/null 2>&1 || {
      echo "acceptance_run.sh: clone failed" >&2; exit 1; }
  fi
fi

TASKS="$DIR/fixtures/acceptance_tasks.txt"
RECEIPT="$OUTDIR/receipt.json"
CSV="$OUTDIR/results.csv"

if [ "$GATE_ON" -eq 1 ]; then
  ARM="ral-ir-gate"
  "$RAL/build_index.sh" --repo "$REPO" --out "$RECEIPT" --vocab "$RAL/vocab/express.json"
else
  ARM="ral-indexed-control"
  "$RAL/build_index.sh" --repo "$REPO" --out "$RECEIPT"
fi

echo "task_n,arm,gate,bucket,cost_usd,total_tokens,cache_read,cache_write,turns,duration_ms" > "$CSV"

n=0
while IFS= read -r TASK; do
  [ -z "$TASK" ] && continue
  n=$((n+1))

  IR="$("$RAL/ral_ir_gate.sh" --ir "$TASK" "$RECEIPT")" || true
  BUCKET="${IR#target=}"; BUCKET="${BUCKET%% *}"

  PROMPT="$("$RAL/ral_compile.sh" "$TASK" "$RECEIPT")"; CRC=$?

  if [ "$CRC" -eq 10 ]; then
    # GATE hit: the cached fact IS the answer. No model call, $0 marginal cost.
    printf '%s\n' "$PROMPT" > "$OUTDIR/logs/task${n}.served.txt"
    echo "${n},${ARM},hit,${BUCKET},0,0,0,0,0,0" >> "$CSV"
    echo "task $n: GATE HIT (${BUCKET}) - no model call" >&2
    continue
  elif [ "$CRC" -ne 0 ]; then
    echo "task $n: compiler error rc=$CRC" >&2; exit 1
  fi

  OUT=$(cd "$REPO" && claude -p "$PROMPT" \
      --model "$MODEL" \
      --output-format json \
      --allowed-tools "Read,Grep,Glob" \
      --dangerously-skip-permissions 2>>"$OUTDIR/logs/task${n}.err")
  echo "$OUT" > "$OUTDIR/logs/task${n}.json"

  COST=$(echo "$OUT" | jq -r '.total_cost_usd // .cost_usd // "NA"')
  TOK=$(echo "$OUT" | jq -r '(.usage.input_tokens // 0) + (.usage.output_tokens // 0)')
  CR=$(echo "$OUT" | jq -r '.usage.cache_read_input_tokens // 0')
  CW=$(echo "$OUT" | jq -r '.usage.cache_creation_input_tokens // 0')
  TURNS=$(echo "$OUT" | jq -r '.num_turns // "NA"')
  DUR=$(echo "$OUT" | jq -r '.duration_ms // "NA"')
  echo "${n},${ARM},miss,${BUCKET},${COST},${TOK},${CR},${CW},${TURNS},${DUR}" >> "$CSV"

  echo "$OUT" | jq -r '.result // ""' > "$OUTDIR/logs/task${n}.answer.txt"
  FILED="$("$RAL/ral_compile.sh" --file-answer "$TASK" "$RECEIPT" "$OUTDIR/logs/task${n}.answer.txt")"
  echo "task $n done (miss, filed under ${FILED})" >&2
done < "$TASKS"

echo >&2
awk -F, 'NR>1 && $5 != "NA" {c+=$5} END {printf "cumulative cost through task %d: $%.3f\n", NR-1, c}' "$CSV" >&2
echo "acceptance results: $CSV" >&2
