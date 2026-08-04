# Harness registry schema

One row per harness in `registry.json`. Every field below is required on every
row; `conformance.test.sh` fails when one is missing, wrongly typed, or
internally inconsistent. `null` is a real value with a meaning, not a way to
skip a field: it says "this harness has no such thing", which is different from
"nobody has checked".

The column that matters most is **consumer** - the FirstMate script that reads
this fact today. That is what makes the registry a registry rather than a
document: each field exists because some `bin/*.sh` currently hard-codes it.

| Field | Type | Consumer | Meaning |
|---|---|---|---|
| `name` | string | all | The adapter name. `config/crew-harness` holds exactly this. |
| `status` | `verified` \| `unverified` | `bin/fm-bootstrap.sh` | Whether the adapter has been driven end to end. FirstMate refuses to dispatch on an unverified adapter. |
| `verified.date` / `.version` | string | - | When, and against which release. A fact with no version is a rumour. |
| `binary` | string | `bin/fm-spawn.sh` | The executable name resolved from `PATH`. |
| `version_check.command` / `.expect_re` | string | - | How to confirm the installed version, and the shape of a good answer. |
| `model_discovery` | string | - | The authoritative surface for which models this install can actually reach. Never guess from a model name. |
| `detection.env_markers` | array of `{name, value}` | `bin/fm-harness.sh` | Layer 1 markers. Empty means the harness sets none, which is itself a hazard: a foreign marker retained in a multiplexer environment can win. |
| `detection.hook_env_marker` | string \| null | `bin/fm-harness.sh` | A variable set only inside hooks the harness spawns itself. Checked ahead of Layer 1, because a hook process has lost its ancestry. |
| `detection.ancestry_comm` | array of globs | `bin/fm-harness.sh` | Layer 2 process command names. |
| `session_lock.ancestry_re_fragment` | string | `bin/fm-session-lock-lib.sh` | This harness's alternative inside `FM_HARNESS_RE`. |
| `session_lock.innermost_match` | bool | `bin/fm-session-lock-lib.sh` | `false` only for harnesses whose sessions nest, where the outermost pid is the session. |
| `busy.source` | string | `bin/fm-busy-lib.sh` | The semantic busy source name, exactly as `fm_busy_sources_for_harness` prints it. |
| `busy.kind` | `hook` \| `plugin` \| `extension` \| `rendered-tail` \| `unknown` | `bin/fm-busy-lib.sh` | How that source is obtained. `unknown` means no semantic source is verified and the harness stays at `unknown` busy state. |
| `busy.busy_events` / `.idle_events` | arrays | `bin/fm-busy-lib.sh` | What opens and closes a turn. Both must be non-empty unless `kind` is `unknown`. |
| `tmux_liveness.comm_globs` | array of globs | `bin/backends/tmux.sh` | Process names that mean a live agent. A harness missing from here has its healthy pane read as a dead shell. |
| `composer_idle_re` | string \| null | `bin/fm-composer-lib.sh` | An anchored ERE matching this harness's EMPTY composer row, for harnesses whose idle row is neither blank nor a bare prompt glyph. `null` for the common case. Unanchored patterns are rejected: they match transcript text. |
| `spawn.launch_template` | string | `bin/fm-spawn.sh` | The launch command, placeholders and all. |
| `spawn.brief_delivery` | `positional` \| `pointer-after-ready` | `bin/fm-spawn.sh` | Whether the brief rides the launch command or is typed in afterwards. |
| `spawn.autonomy_flag` | string \| null | `bin/fm-spawn.sh` | What makes the worker unattended. `null` means the harness has no permission gate. |
| `spawn.ready_gate` | string \| null | `bin/fm-spawn.sh` | The observable that says the TUI will accept input. Required when delivery is `pointer-after-ready`. |
| `spawn.delivery_confirm` | string \| null | `bin/fm-spawn.sh` | The observable proving the pointer actually landed - a send returning success is not proof. Required when delivery is `pointer-after-ready`. |
| `launch_axes.model_flag` | string \| null | `bin/fm-spawn.sh` | Printf template for the model flag. |
| `launch_axes.effort_flag` | string \| null | `bin/fm-spawn.sh` | Printf template for the reasoning-effort flag. `null` means no launch flag exists and a requested effort stays in task metadata. |
| `launch_axes.effort_values` | array | `bin/fm-bootstrap.sh` | Exactly the values the flag accepts, from `low`/`medium`/`high`/`xhigh`/`max`. Must be empty when `effort_flag` is `null` - `crew_dispatch_validate` rejects an effort for a flagless harness. |
| `lifecycle.exit_command` | string | operators | How to exit cleanly. |
| `lifecycle.interrupt` | string | operators | How to cancel a turn. |
| `lifecycle.skill_invocation` | string | `bin/fm-send.sh` | The skill-invocation form, which decides whether a popup settle is needed. |
| `lifecycle.resume` | string | operators | How to resume an exited session. |
| `primary.supported` | bool | `docs/turnend-guard.md` | Whether FirstMate itself can run on this harness. |
| `primary.session_start` | string \| null | `bin/fm-sessionstart-nudge.sh` | The session-start delivery mechanism, including where it is fail-open. |
| `primary.turnend_guard` | string \| null | `docs/turnend-guard.md` | The "no turn ends blind" integration. Required when `primary.supported`. |
| `primary.supervision` | string \| null | `docs/supervision-protocols/` | The watcher wake protocol. Required when `primary.supported`. |
| `*.notes` | string | - | Free text. Optional, and the right home for the one weird fact that explains the row. |

## Adding a harness

1. Verify it empirically, the way `.agents/skills/harness-adapters/SKILL.md`
   describes. The registry records verification; it does not substitute for it.
2. Add the row.
3. Run `conformance.test.sh`. Every field the hand-written adapters need but
   the row lacks fails there, by name.
4. Wire the adapters, using `fm-harness-registry.sh render` for the shared
   fragments so the registry and the scripts cannot disagree.

Step 3 is the whole point. Before this existed, a missing tmux liveness glob or
an absent `crew_dispatch_validate` entry surfaced as a misread pane or a
rejected dispatch, at runtime, on somebody else's task.
