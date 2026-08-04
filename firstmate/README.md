# FirstMate additions

`install.sh` clones [`kunchenguid/firstmate`](https://github.com/kunchenguid/firstmate)
into `~/kun-agent-workspace`. That repo is upstream and this one has no write
access to it, so FirstMate work that belongs to this setup lives here.

Two things live in this directory:

| | |
|---|---|
| `patches/` + `apply-overlay.sh` | jcode as a verified FirstMate harness, replayed onto the fresh clone |
| `harness-registry/` | one declarative table of every harness adapter, plus the suite that keeps it honest |

Run everything with `firstmate/run-tests.sh`.

---

## jcode as a FirstMate harness

FirstMate ships adapters for claude, codex, opencode, pi, pi-signed, grok, and
kimi. `patches/` adds jcode 0.64.2 as an eighth, both as a **crewmate** harness
(FirstMate dispatches workers onto it) and as a **primary** harness (FirstMate
itself runs on it).

The four commits are the verified work from the FirstMate reference checkout,
rebased onto current upstream. What they add:

- `bin/fm-spawn.sh` - the launch template, the start-choice dismissal, and
  readiness-gated brief delivery. jcode accepts no positional prompt, so the
  brief is typed in after the TUI is live and confirmed rather than passed on
  the command line.
- `bin/fm-jcode-lifecycle-hook.sh` - a new file owning the marker-delimited
  FirstMate region in `$JCODE_HOME/config.toml`, the always-silent hook script,
  and the private per-task token registry.
- `bin/fm-busy-lib.sh` - the `jcode-hook` semantic busy source.
- `bin/fm-harness.sh` - detection, with `JCODE_HOOK_EVENT` checked ahead of
  every other harness's marker.
- `bin/fm-session-lock-lib.sh`, `bin/backends/tmux.sh`, `bin/fm-bootstrap.sh` -
  ancestry, pane liveness, and dispatch validation.
- `bin/fm-composer-lib.sh` - jcode's empty-composer pattern.
- `bin/fm-turnend-guard-jcode.sh`, `bin/fm-sessionstart-nudge-jcode.sh` - the
  primary integrations.
- `tests/fm-jcode-harness.test.sh`, `tests/fm-jcode-primary.test.sh` - 20 tests,
  run against the applied overlay by `overlay.test.sh`.

Three facts drive most of the adapter, and they are the reason this is a real
port rather than a name added to some case statements:

1. **jcode is client/server, and the server resolves the tool manifest.** A bare
   client attaches to whatever shared user-wide server is running, so
   `--disabled-tools` and `JCODE_SWARM_ENABLED=0` are accepted and then ignored.
   Every worker therefore launches with a private `XDG_RUNTIME_DIR`, which gives
   it its own server started with FirstMate's flags.
2. **No lifecycle hook except `pre_tool` reaches model context.** A jcode turn
   end cannot be blocked, so both primary integrations inject with
   `jcode transcript --mode send` instead.
3. **jcode sets no session environment marker.** A foreign marker inherited from
   the launching environment wins detection, which is why the hook marker is
   checked first and why a primary must be launched from a clean terminal.

Upstream PR [#1548](https://github.com/kunchenguid/firstmate/pull/1548) carries
the crewmate half of this work and is unmerged. This series supersedes it: it
also carries the primary-harness half and the two defects that verification
turned up.

### Why a replayed patch series

The alternative was vendoring patched copies of the touched FirstMate files and
copying them in after the clone. That was rejected. The series touches 28 files,
and the changes to shared ones are small hunks in large scripts -
`bin/fm-spawn.sh` alone is ~1900 lines. A vendored copy freezes all 1900 of
them, so every unrelated upstream fix to `fm-spawn.sh` is silently reverted on
the next install, and nothing anywhere reports that it happened.

A replayed series has the opposite failure mode, which is the one worth having:
it fails **loudly and completely**. `apply-overlay.sh` rebuilds a
`kunfig/jcode-harness` branch from `origin/main` on every install and replays
the series with `git am --3way`. Upstream drift inside the surrounding lines is
absorbed; drift that genuinely conflicts stops the apply, restores FirstMate to
plain `main`, and says so. You get working FirstMate without jcode, never a
half-patched one, and never a silently stale one.

That is not hypothetical. Between the series being written and being brought
here, upstream moved 10 commits ahead and refactored the exact tmux liveness
case the adapter edits, plus made `--mode` and `--yolo` mandatory for a ship
spawn. Refreshing the series against that is a ten-minute rebase. Noticing that
a vendored `fm-spawn.sh` had quietly reverted five upstream fixes is not.

The script also refuses to touch a checkout with uncommitted changes, refuses a
branch it does not own, and refuses to rewrite `kunfig/jcode-harness` if it
carries more commits than the series - a crewmate mid-task and a captain editing
FirstMate by hand both look like the first case.

### Install flow

`install.sh` clones FirstMate, then runs `firstmate/apply-overlay.sh`. That
script owns the update, which is why there is no `git pull` in the FirstMate
step any more: it fetches `origin/main`, fast-forwards local `main`, rebuilds
the overlay branch on top, and leaves FirstMate checked out on it.

`verify.sh` reports the overlay as a NOTE rather than a failure - FirstMate
works fine without jcode.

Re-run it by hand any time:

```bash
~/.kunfig/firstmate/apply-overlay.sh
```

### Refreshing the series

`patches/BASE` records the upstream commit the series was last verified against.
When `apply-overlay.sh` reports a conflict:

```bash
git -C ~/kun-agent-workspace fetch origin main
git -C ~/kun-agent-workspace checkout -b jcode-refresh kunfig/jcode-harness
git -C ~/kun-agent-workspace rebase origin/main            # resolve conflicts
git -C ~/kun-agent-workspace format-patch --no-signature \
  -o ~/.kunfig/firstmate/patches origin/main..jcode-refresh
```

Delete the old `patches/*.patch` first, update `patches/BASE`, then run
`firstmate/run-tests.sh` - it applies the refreshed series to a throwaway clone
and runs FirstMate's own jcode suites against the result.

---

## The harness adapter registry

`harness-registry/registry.json` is one declarative row per harness. It exists
because adding jcode meant hand-editing seven scripts, each with its own copy of
"which harnesses are real":

```
bin/fm-spawn.sh            launch template, model flag, brief delivery
bin/fm-busy-lib.sh         semantic busy source
bin/fm-harness.sh          env markers and process ancestry
bin/fm-session-lock-lib.sh FM_HARNESS_RE
bin/fm-bootstrap.sh        verified list, and the effort values per harness
bin/fm-composer-lib.sh     empty-composer pattern
bin/backends/tmux.sh       pane liveness classification
```

Miss one and nothing complains. Miss the tmux glob and a healthy pane reads as a
dead shell. Miss the `crew_dispatch_validate` entry and dispatch is rejected with
a message about an unverified harness that you just verified. Both surface at
runtime, on somebody else's task.

`harness-registry/SCHEMA.md` documents every field and names the script that
consumes it. All eight verified harnesses are entered, jcode first.

### Using it

```bash
harness-registry/fm-harness-registry.sh list
harness-registry/fm-harness-registry.sh show jcode
harness-registry/fm-harness-registry.sh field jcode busy.source
harness-registry/fm-harness-registry.sh render session-lock-re
```

`render` emits the exact shared fragments the scripts embed - the
`FM_HARNESS_RE` value, the tmux liveness alternation, the bootstrap verified
list - so the registry can be compared against a real checkout instead of
drifting beside it.

### The conformance suite

`harness-registry/conformance.test.sh` runs three layers:

1. **Shape** - every row carries every declared field, typed correctly.
2. **Consumer** - every row carries what each hand-written adapter reads, plus
   the consistency rules between them. Post-launch brief delivery without a
   delivery confirmation fails here. So does an effort flag with no accepted
   values, an unanchored composer pattern, and a primary-capable harness with no
   supervision protocol.
3. **Fidelity** - the rows match reality. The jcode row is checked against this
   repo's own patch series, always. Every row is checked against a real
   FirstMate checkout when one is reachable, and skipped when not.

`conformance-negative.test.sh` breaks the registry sixteen ways and asserts the
suite rejects each one, with a control run proving the unmutated registry still
passes under the same conditions. A conformance suite that cannot fail is
decoration.

### Scope

The registry is a **source of truth and a gate**, not yet a code generator.
FirstMate's scripts still hold their own case statements; the registry renders
what they should contain and the suite fails when they disagree. Making the
scripts read the registry directly means editing upstream FirstMate, which is
exactly the write access this repo does not have. When the registry has proven
itself here, it is a small step to add to the overlay.
