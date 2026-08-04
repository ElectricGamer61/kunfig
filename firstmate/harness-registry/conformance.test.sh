#!/usr/bin/env bash
# Conformance suite for the FirstMate harness adapter registry.
#
#   firstmate/harness-registry/conformance.test.sh
#
# Three layers, cheapest first:
#
#   1. Shape      every entry carries the fields the schema declares, typed right.
#   2. Consumer   every entry carries the fields each of FirstMate's hand-written
#                 adapters reads. This is the point of the registry: a harness
#                 added without, say, a tmux liveness glob fails HERE, at
#                 authoring time, instead of silently at 3am when a crewmate's
#                 pane is misread as dead.
#   3. Fidelity   the rendered fragments match what a real FirstMate checkout
#                 actually contains. Skipped, not failed, when no checkout is
#                 reachable; the jcode row is instead checked against this
#                 repo's own vendored patch series, which always is.
#
# Set FM_CHECKOUT to point layer 3 somewhere other than ~/kun-agent-workspace.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY="${FM_HARNESS_REGISTRY:-$HERE/registry.json}"
RG="$HERE/fm-harness-registry.sh"
FM_CHECKOUT="${FM_CHECKOUT:-${FM_HOME:-$HOME/kun-agent-workspace}}"
PATCHES="$HERE/../patches"

pass=0 fail=0 skip=0

ok()   { pass=$((pass + 1)); printf '  ok   %s\n' "$1"; }
bad()  { fail=$((fail + 1)); printf '  FAIL %s\n     %s\n' "$1" "${2:-}"; }
note() { skip=$((skip + 1)); printf '  skip %s (%s)\n' "$1" "$2"; }

check() {  # <name> <condition-output-empty-means-pass>
  local name=$1 detail=$2
  if [ -z "$detail" ]; then ok "$name"; else bad "$name" "$detail"; fi
}

command -v jq >/dev/null 2>&1 || { echo "conformance: jq is required" >&2; exit 2; }
[ -f "$REGISTRY" ] || { echo "conformance: no registry at $REGISTRY" >&2; exit 2; }

echo "registry: $REGISTRY"
echo
echo "1. shape"

check "registry parses as JSON" \
  "$(jq -e . "$REGISTRY" >/dev/null 2>&1 || echo 'jq could not parse it')"

check "schema_version is a positive integer" \
  "$(jq -r 'if (.schema_version | type) == "number" and .schema_version > 0
            then "" else "schema_version is \(.schema_version | tojson)" end' "$REGISTRY")"

check "harness names are unique and non-empty" \
  "$(jq -r '[.harnesses[].name] as $n
            | if ($n | length) == ($n | unique | length) and ([$n[] | select(. == "")] | length) == 0
              then "" else "duplicate or empty name in \($n | tojson)" end' "$REGISTRY")"

check "every status is verified or unverified" \
  "$(jq -r '[.harnesses[] | select(.status != "verified" and .status != "unverified") | .name]
            | if length == 0 then "" else "bad status on \(join(", "))" end' "$REGISTRY")"

# The required-field table. Each line is <jq-path> <type>, where type is one of
# string, nonempty-string, array, bool, object, or nullable-string.
REQUIRED='
name nonempty-string
status nonempty-string
verified.date nonempty-string
verified.version nonempty-string
binary nonempty-string
version_check.command nonempty-string
version_check.expect_re nonempty-string
model_discovery nonempty-string
detection.env_markers array
detection.hook_env_marker nullable-string
detection.ancestry_comm array
session_lock.ancestry_re_fragment nonempty-string
session_lock.innermost_match bool
busy.source nonempty-string
busy.kind nonempty-string
busy.busy_events array
busy.idle_events array
tmux_liveness.comm_globs array
composer_idle_re nullable-string
spawn.launch_template nonempty-string
spawn.brief_delivery nonempty-string
spawn.autonomy_flag nullable-string
spawn.ready_gate nullable-string
spawn.delivery_confirm nullable-string
launch_axes.model_flag nullable-string
launch_axes.effort_flag nullable-string
launch_axes.effort_values array
lifecycle.exit_command nonempty-string
lifecycle.interrupt nonempty-string
lifecycle.skill_invocation nonempty-string
lifecycle.resume nonempty-string
primary.supported bool
'

missing=''
while read -r path type; do
  [ -n "$path" ] || continue
  bad_names=$(jq -r --arg p "$path" --arg t "$type" '
    [ .harnesses[]
      | . as $h
      | (getpath($p | split("."))) as $v
      | select(
          if $t == "nonempty-string" then ($v | type) != "string" or $v == ""
          elif $t == "nullable-string" then $v != null and ($v | type) != "string"
          elif $t == "array" then ($v | type) != "array"
          elif $t == "bool" then ($v | type) != "boolean"
          else ($v | type) != $t end)
      | $h.name ]
    | join(", ")' "$REGISTRY")
  [ -n "$bad_names" ] && missing="$missing$path ($type): $bad_names"$'\n'
done <<< "$REQUIRED"
check "every entry supplies every required field, typed correctly" "${missing%$'\n'}"

echo
echo "2. consumer requirements"

# Each of FirstMate's hand-written adapters, and the registry fields it reads.
# A verified harness missing any of them cannot be wired up without hand-editing
# that script, which is exactly what this registry exists to stop.
consumer() {  # <script> <jq-condition-selecting-BAD-entries> <what>
  local script=$1 cond=$2 what=$3
  local names
  names=$(jq -r "[ .harnesses[] | select(.status == \"verified\") | select($cond) | .name ] | join(\", \")" "$REGISTRY")
  check "$script: $what" "${names:+missing on $names}"
}

consumer "bin/fm-harness.sh" \
  '(.detection.ancestry_comm | length) == 0 and (.detection.env_markers | length) == 0 and .detection.hook_env_marker == null' \
  "at least one detection signal (env marker, hook marker, or ancestry comm)"

consumer "bin/fm-session-lock-lib.sh" \
  '.session_lock.ancestry_re_fragment == ""' \
  "an ancestry regex fragment for FM_HARNESS_RE"

consumer "bin/fm-busy-lib.sh" \
  '.busy.kind != "unknown" and ((.busy.busy_events | length) == 0 or (.busy.idle_events | length) == 0)' \
  "both a busy and an idle event whenever a semantic source is claimed"

consumer "bin/backends/tmux.sh" \
  '(.tmux_liveness.comm_globs | length) == 0' \
  "at least one comm glob for agent-process liveness"

consumer "bin/fm-spawn.sh" \
  '.spawn.launch_template == ""' \
  "a launch template"

consumer "bin/fm-spawn.sh" \
  '.spawn.brief_delivery == "pointer-after-ready" and (.spawn.ready_gate == null or .spawn.delivery_confirm == null)' \
  "a ready gate and a delivery confirmation whenever the brief is delivered after launch"

consumer "bin/fm-bootstrap.sh" \
  '.launch_axes.effort_flag == null and (.launch_axes.effort_values | length) > 0' \
  "effort values only when an effort flag exists (crew_dispatch_validate rejects the rest)"

consumer "bin/fm-bootstrap.sh" \
  '.launch_axes.effort_flag != null and (.launch_axes.effort_values | length) == 0' \
  "the accepted effort values whenever an effort flag exists"

consumer "bin/fm-composer-lib.sh" \
  '.composer_idle_re != null and (.composer_idle_re | test("^\\^") | not)' \
  "an anchored empty-composer pattern (an unanchored one matches transcript text)"

consumer "docs/turnend-guard.md" \
  '.primary.supported == true and (.primary.turnend_guard == null or .primary.supervision == null)' \
  "a turn-end guard and a supervision protocol for every primary-capable harness"

check "effort values come from the shared vocabulary" \
  "$(jq -r '[ .harnesses[]
              | . as $h
              | .launch_axes.effort_values[] as $e
              | select(["low","medium","high","xhigh","max"] | index($e) | not)
              | "\($h.name)=\($e)" ] | join(", ")' "$REGISTRY")"

check "brief_delivery is a known strategy" \
  "$(jq -r '[ .harnesses[] | . as $h
              | select(["positional","pointer-after-ready"] | index($h.spawn.brief_delivery) | not)
              | $h.name ] | join(", ")' "$REGISTRY")"

check "busy.kind is a known strategy" \
  "$(jq -r '[ .harnesses[] | . as $h
              | select(["hook","plugin","extension","rendered-tail","unknown"] | index($h.busy.kind) | not)
              | $h.name ] | join(", ")' "$REGISTRY")"

check "an unknown busy kind claims no events" \
  "$(jq -r '[ .harnesses[] | select(.busy.kind == "unknown" and ((.busy.busy_events | length) + (.busy.idle_events | length)) > 0) | .name ]
            | join(", ")' "$REGISTRY")"

echo
echo "3. fidelity"

echo "  jcode row vs this repo's vendored patch series"
if [ -d "$PATCHES" ] && ls "$PATCHES"/*.patch >/dev/null 2>&1; then
  series=$(cat "$PATCHES"/*.patch)
  want_lock=$("$RG" field jcode session_lock.ancestry_re_fragment)
  want_busy=$("$RG" field jcode busy.source)
  want_glob=$("$RG" field jcode tmux_liveness.comm_globs)
  want_hookmarker=$("$RG" field jcode detection.hook_env_marker)
  want_launch=$("$RG" field jcode spawn.launch_template)
  want_confirm=$("$RG" field jcode spawn.delivery_confirm)
  want_composer=$("$RG" field jcode composer_idle_re)

  # A here-string, not a pipe: `grep -q` exits at the first match, and under
  # `pipefail` the SIGPIPE that kills the writer would fail every hit.
  has() { grep -Fq -- "$1" <<<"$series"; }

  check "patch series adds |$want_lock to FM_HARNESS_RE" \
    "$(has "|$want_lock|" || echo "no FM_HARNESS_RE line contains |$want_lock|")"
  check "patch series adds the $want_busy busy source" \
    "$(has "$want_busy" || echo "$want_busy not present")"
  check "patch series adds the $want_glob tmux liveness glob" \
    "$(has "$want_glob" || echo "$want_glob not present")"
  check "patch series detects on $want_hookmarker" \
    "$(has "$want_hookmarker" || echo "$want_hookmarker not present")"
  check "registry launch template matches the patched fm-spawn template" \
    "$(has "$want_launch" || echo "the registry template is not the one fm-spawn.sh gains")"
  check "registry delivery confirmation matches the patched fm-spawn gate" \
    "$(has "$want_confirm" || echo "'$want_confirm' not present")"
  check "registry composer pattern matches the patched fm-composer-lib pattern" \
    "$(has "$want_composer" || echo "the registry pattern is not the one fm-composer-lib.sh gains")"
else
  note "vendored patch series" "no patches at $PATCHES"
fi

echo "  rendered fragments vs a real FirstMate checkout"
if [ -f "$FM_CHECKOUT/bin/fm-session-lock-lib.sh" ]; then
  actual=$(sed -n "s/^FM_HARNESS_RE='\(.*\)'$/\1/p" "$FM_CHECKOUT/bin/fm-session-lock-lib.sh")
  rendered=$("$RG" render session-lock-re)
  # Compare as sets: FirstMate orders the alternation for readability, and the
  # registry has no reason to inherit that ordering.
  norm() { printf '%s' "$1" | tr '|' '\n' | sort | paste -sd'|' -; }
  check "FM_HARNESS_RE covers exactly the verified harnesses" \
    "$([ "$(norm "$actual")" = "$(norm "$rendered")" ] || echo "checkout: $actual / registry: $rendered")"

  # Every registry comm glob must appear in the tmux backend's process-name
  # vocabulary. Matched against the whole file rather than one line, because
  # upstream has already moved that case once (#1577 extracted it into
  # fm_backend_tmux_classify_process_name) and will again.
  missing_globs=''
  while read -r g; do
    [ -n "$g" ] || continue
    grep -Fq -- "$g" "$FM_CHECKOUT/bin/backends/tmux.sh" || missing_globs="$missing_globs $g"
  done < <(jq -r '.harnesses[] | select(.status == "verified") | .tmux_liveness.comm_globs[]' "$REGISTRY" | sort -u)
  check "every registry comm glob is in bin/backends/tmux.sh's process-name vocabulary" \
    "${missing_globs:+not matched:$missing_globs}"

  missing_busy=''
  while read -r s; do
    [ -n "$s" ] || continue
    grep -Fq -- "$s" "$FM_CHECKOUT/bin/fm-busy-lib.sh" || missing_busy="$missing_busy $s"
  done < <(jq -r '.harnesses[] | select(.status == "verified" and .busy.kind != "unknown") | .busy.source' "$REGISTRY" | tr ' ' '\n' | sort -u)
  check "every registry busy source is known to bin/fm-busy-lib.sh" \
    "${missing_busy:+unknown to fm-busy-lib.sh:$missing_busy}"

  missing_boot=''
  while read -r n; do
    [ -n "$n" ] || continue
    grep -Fq -- "\"$n\"" "$FM_CHECKOUT/bin/fm-bootstrap.sh" || missing_boot="$missing_boot $n"
  done < <("$RG" verified)
  check "every verified harness is in bin/fm-bootstrap.sh's verified list" \
    "${missing_boot:+absent:$missing_boot}"
else
  note "FirstMate checkout cross-check" "no checkout at $FM_CHECKOUT"
fi

echo
printf '%d passed, %d failed, %d skipped\n' "$pass" "$fail" "$skip"
[ "$fail" -eq 0 ]
