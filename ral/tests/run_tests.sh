#!/usr/bin/env bash
# RAL's full deterministic test suite. Zero LLM calls, no API key, no network.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RC=0
"$DIR/test_invariants.sh" || RC=1
"$DIR/run_gate_tests.sh" "$@" || RC=1
echo
[ "$RC" -eq 0 ] && echo "RAL deterministic suite: PASS" || echo "RAL deterministic suite: FAIL"
exit "$RC"
