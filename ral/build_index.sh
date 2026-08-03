#!/usr/bin/env bash
# RAL compiler stage: deterministic repo index pack (RAL Trial 03, adopted).
# Seeds a RECEIPT with a static file list plus each file's require() targets. No LLM
# calls; this is what removes RAL's cold-start cost on task 1.
#
# Usage: build_index.sh --repo <dir> --out <receipt.json> [--vocab <bucket_vocab.json>]
#   --vocab merges a hand-authored bucket vocabulary into the seeded receipt, so the
#   Task-IR GATE has something to classify against. Buckets start empty and grow from
#   answered tasks (see ral_compile.sh --file-answer).

set -euo pipefail

REPO=""; OUT=""; VOCAB=""
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) REPO="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --vocab) VOCAB="$2"; shift 2 ;;
    --help|-h) sed -n '2,11p' "$0"; exit 0 ;;
    *) echo "build_index.sh: unknown argument: $1" >&2; exit 2 ;;
  esac
done
if [ -z "$REPO" ] || [ -z "$OUT" ]; then
  echo "usage: build_index.sh --repo <dir> --out <receipt.json> [--vocab <bucket_vocab.json>]" >&2
  exit 2
fi
if [ ! -d "$REPO/lib" ]; then
  echo "build_index.sh: no lib/ directory under $REPO" >&2; exit 2
fi

FILES=$(cd "$REPO" && find lib -name '*.js' | sort)
FILES_JSON=$(printf '%s\n' "$FILES" | jq -R . | jq -s 'map(select(. != ""))')

FACTS=()
for f in $FILES; do
  REQS=$(grep -oE "require\('[^']+'\)" "$REPO/$f" 2>/dev/null | sort -u | tr '\n' ' ' || true)
  FACTS+=("$f requires: ${REQS:-none}")
done
FACTS_JSON=$(printf '%s\n' "${FACTS[@]}" | jq -R . | jq -s .)

VOCAB_JSON='{}'
if [ -n "$VOCAB" ]; then
  if [ ! -r "$VOCAB" ]; then echo "build_index.sh: vocab not readable: $VOCAB" >&2; exit 2; fi
  VOCAB_JSON=$(jq -c '.bucket_vocab // .' "$VOCAB")
fi

jq -n --argjson files "$FILES_JSON" --argjson facts "$FACTS_JSON" --argjson vocab "$VOCAB_JSON" \
  '{files_touched: $files, symbols: {}, facts: $facts, bucket_vocab: $vocab, buckets: {}}' > "$OUT"

echo "index written: $OUT" >&2
