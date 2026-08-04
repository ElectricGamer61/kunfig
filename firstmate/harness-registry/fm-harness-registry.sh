#!/usr/bin/env bash
# Query and render the declarative FirstMate harness adapter registry.
#
#   fm-harness-registry.sh list                    every harness name
#   fm-harness-registry.sh verified                names with status=verified
#   fm-harness-registry.sh show <harness>          one entry as JSON
#   fm-harness-registry.sh field <harness> <path>  one field, e.g. busy.source
#   fm-harness-registry.sh render <fragment>       a shared fragment (see below)
#   fm-harness-registry.sh check                   registry is loadable and shaped
#
# `render` produces the exact strings FirstMate's hand-written adapters embed
# today, so the registry can be checked against them instead of drifting beside
# them. Fragments:
#
#   session-lock-re        the FM_HARNESS_RE value in bin/fm-session-lock-lib.sh
#   tmux-liveness-case     the alive) case pattern in bin/backends/tmux.sh
#   bootstrap-verified     the verified-harness case pattern in bin/fm-bootstrap.sh
#   bootstrap-verified-jq  the jq verified() array in bin/fm-bootstrap.sh
#   spawn-harness-case     the bare-adapter-name case pattern in bin/fm-spawn.sh
#   effort-table           harness<TAB>comma-separated supported effort values
#
# Ordering is registry order for the case patterns FirstMate writes by hand
# (they are read by humans) and is asserted by conformance.test.sh, so a
# rendered fragment and the shipped script can be compared literally.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY="${FM_HARNESS_REGISTRY:-$HERE/registry.json}"

command -v jq >/dev/null 2>&1 || { echo "fm-harness-registry: jq is required" >&2; exit 2; }
[ -f "$REGISTRY" ] || { echo "fm-harness-registry: no registry at $REGISTRY" >&2; exit 2; }

q() { jq -r "$@" "$REGISTRY"; }

usage() { sed -n '2,/^set -euo/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//;$d' >&2; exit 2; }

cmd=${1:-}
case "$cmd" in
  list)
    q '.harnesses[].name'
    ;;
  verified)
    q '.harnesses[] | select(.status == "verified") | .name'
    ;;
  show)
    [ $# -eq 2 ] || usage
    out=$(q --arg n "$2" '.harnesses[] | select(.name == $n)')
    [ -n "$out" ] || { echo "fm-harness-registry: no harness '$2'" >&2; exit 1; }
    printf '%s\n' "$out"
    ;;
  field)
    [ $# -eq 3 ] || usage
    entry=$(q --arg n "$2" '.harnesses[] | select(.name == $n)')
    [ -n "$entry" ] || { echo "fm-harness-registry: no harness '$2'" >&2; exit 1; }
    # The path is data, never spliced into the program text.
    printf '%s' "$entry" | jq -r --arg p "$3" '
      getpath($p | split("."))
      | if . == null then "" elif type == "array" then join(" ") else tostring end'
    ;;
  render)
    [ $# -eq 2 ] || usage
    case "$2" in
      session-lock-re)
        q '[.harnesses[] | select(.status == "verified") | .session_lock.ancestry_re_fragment]
           | join("|")'
        ;;
      tmux-liveness-case)
        # Globs, in registry order, with the pi family's literal comms last so
        # the pattern reads the way the shipped script writes it.
        q '[.harnesses[] | select(.status == "verified") | .tmux_liveness.comm_globs[]]
           | unique_by(.) as $u
           | ([.[] | select(startswith("*"))] | unique) + ([.[] | select(startswith("*") | not)] | unique)
           | join("|")'
        ;;
      bootstrap-verified)
        q '[.harnesses[] | select(.status == "verified") | .name] | join("|")'
        ;;
      bootstrap-verified-jq)
        q '[.harnesses[] | select(.status == "verified") | .name] | tojson'
        ;;
      spawn-harness-case)
        q '[.harnesses[] | select(.status == "verified") | .name] | join("|")'
        ;;
      effort-table)
        q '.harnesses[] | select(.status == "verified")
           | [.name, (.launch_axes.effort_values | join(","))] | @tsv'
        ;;
      *)
        echo "fm-harness-registry: unknown fragment '$2'" >&2
        exit 2
        ;;
    esac
    ;;
  check)
    q '.schema_version' >/dev/null
    n=$(q '.harnesses | length')
    [ "$n" -gt 0 ] || { echo "fm-harness-registry: registry has no harnesses" >&2; exit 1; }
    echo "ok: $n harnesses, schema_version $(q '.schema_version')"
    ;;
  ''|-h|--help|help)
    usage
    ;;
  *)
    echo "fm-harness-registry: unknown command '$cmd'" >&2
    usage
    ;;
esac
