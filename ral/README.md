# RAL

RAL is a task-spec compiler that tries to answer a repo question for less money than
sending it straight to a model. It does that by carrying a **RECEIPT** - a growing record
of what prior tasks in the session established about the repo - and compiling each new
task against it, so the model never re-establishes context it has already paid for.

Two compiler stages are implemented here, both validated by prior RAL trials:

| stage | script | what it does | cost |
|---|---|---|---|
| index pack | `build_index.sh` | seeds the RECEIPT from a static scan (file list + `require()` targets) before task 1 | zero, no model calls |
| Task-IR GATE | `ral_ir_gate.sh` | classifies the task into a canonical bucket and serves that bucket's cached fact instead of calling the model | zero, no model calls |

`ral_compile.sh` is the entry point that wires them together.

## The Task-IR GATE

The problem the GATE solves: a RECEIPT full of facts is useless if the lookup is exact
text matching, because the next task is almost never worded like the one that established
the fact. The GATE classifies the *task* instead of matching its text.

Scoring, ported verbatim from the trial extractors and deliberately not retuned:

1. Each bucket declares **two independent keyword families** - a topic word and an
   action/context word. A bucket scores 0, 1, or 2.
2. **Confidence gate at score >= 2.** One family alone is not evidence.
3. An exact top-score tie is broken by a static **specificity rank**, never by scan order.
4. Anything below the threshold is `unmatched`.

**The invariant.** Below the threshold the GATE never guesses. It reports no match, and
the caller pays for a fresh call. Both trials' 0% false-match results depend entirely on
this fallback, not on the keyword lists - it is the actual safety property, and it must
not be weakened for a hit-rate gain. `tests/test_invariants.sh` holds it as an executable
contract: a confident-but-uncached bucket is a miss, a vocabulary-less receipt is a miss,
and a low-confidence answer is never cached under any bucket.

### Buckets grow from answered tasks

The keyword vocabulary is hand-authored per repo (`vocab/express.json`); auto-deriving it
from the index pack is the next iteration, not part of this stage. But the *facts* are
not hand-authored. On a GATE miss, once the caller has a real answer,
`ral_compile.sh --file-answer` extracts its `FACT:`/`FILES:` lines and files them under
the bucket the extractor identified for that task - so the next paraphrase of it is a
hit. Only a confident classification caches; an ambiguous task files into the global fact
list and touches no bucket, so it cannot poison one.

## Usage

```bash
# 1. seed a RECEIPT from a static scan of the repo (zero cost)
ral/build_index.sh --repo /path/to/repo --out receipt.json --vocab ral/vocab/express.json

# 2. compile a task
ral/ral_compile.sh "Where is routing dispatch implemented?" receipt.json
#   exit 10 -> GATE hit: stdout IS the answer, skip the model call
#   exit 0  -> GATE miss: stdout is the prompt to send

# 3. after a miss is answered, file the answer back so coverage grows
ral/ral_compile.sh --file-answer "<task>" receipt.json answer.txt
```

`ral_ir_gate.sh` is usable on its own: default mode serves facts (exit 0) or misses
silently (exit 1); `--ir` prints `target=<bucket> confidence=<high|none> score=<n>` for
classification only.

## Tests

### Deterministic suite - zero cost, no API key, no network

```bash
ral/tests/run_tests.sh
```

Safe to run in CI as-is. It replays both trials' fixture sets against the real
`ral_ir_gate.sh` and asserts hit rate, zero hard false matches, zero adversarial
over-triggers, and that the per-prompt outcomes still reproduce the trials' recorded
results byte-for-byte, which locks the ported logic against silent drift.

| fixture set | true-match hits | hard false matches | adversarial over-triggers |
|---|---|---|---|
| Trial 06 - expressjs/express, 24 + 12 prompts | 21/24 (87.5%) | 0 | 0/12 |
| Trial 07 - tj/commander.js, 24 + 12 prompts | 23/24 (95.8%) | 0 | 0/12 |

The 4 combined misses are all `unmatched` fallbacks - the safe, cost-neutral outcome, not
wrong answers. Both rows match the trials exactly.

That drift lock is not decorative: the first implementation here serialized the bucket
vocabulary through `jq @tsv`, which escapes backslashes and silently turned every `\b`
word boundary into a literal `\b`. Scores changed, a false match appeared, and the
byte-comparison against the recorded trial results is what caught it.

### Acceptance re-run - COSTS REAL MONEY

```bash
ral/tests/acceptance_run.sh                # full pipeline, GATE on
ral/tests/acceptance_run.sh --no-gate ...  # control arm, GATE disabled
```

Replays Trial 02/03's original 8-task set against a shallow clone of `expressjs/express`
with real `claude -p` calls - same tasks, same `--allowed-tools Read,Grep,Glob`, same
`sonnet` model, same driver shape as Trial 03's `driver_indexed.sh`. Raw CSVs, per-task
JSON, and answers are in `tests/results/`.

## Acceptance results

| | Trial 03 (recorded, 2026-08-01) | control, GATE off (today) | full pipeline, GATE on (today) |
|---|---|---|---|
| cumulative cost, 8 tasks | $2.250 | $1.074 | **$1.158** |
| paid model calls | 8 | 8 | **7** |
| turns | 31 | 35 | 32 |

**No regression against Trial 03**: $1.158 vs $2.250, roughly half the cost, with answers
spot-checked correct (below).

**But almost none of that gap is the GATE's doing, and the honest comparison is less
flattering.** The control arm - this same pipeline with the bucket vocabulary removed, so
the GATE can never fire, i.e. a Trial 03 replica run today - also came in at ~$1.07. The
~50% drop from Trial 03's recorded number is environment drift since 2026-08-01 (express
HEAD moved, a newer Claude Code CLI, different model behavior), not this change.

Against that control, the GATE arm cost **$0.084 more** ($1.158 vs $1.074) despite making
**one fewer paid call**. Per-task cost varies far more than a single avoided call is
worth: the GATE arm's task 7 alone ran 10 turns / $0.316 while the control's ran 3 turns
/ $0.105, and that single task swamps the ~$0.13 saved by serving task 6 for free. On an
8-task set this size the dollar total is noise-dominated; **paid calls (7 vs 8) is the
only clean, deterministic measure of the GATE's effect here.**

That is expected rather than disappointing, and it is a limitation of this acceptance set
rather than of the mechanism: Trial 02/03's 8 tasks contain exactly *one* paraphrase pair
(task 1 "Where is routing dispatch implemented" and task 6 "Explain the Router/Layer
relationship" both resolve to `routing_internals`), so at most one hit was ever available.
The GATE's value is proportional to how paraphrase-heavy the workload is, and that is what
the deterministic fixture suites above actually measure - 44/48 hits across two repos.

### Answer quality

Spot-checked tasks 1, 7, and 8, plus the one substituted answer:

- **Task 1** (routing dispatch) and **task 8** (HEAD shortcut diff) are correct and agree
  with Trial 03's independently established facts: dispatch lives in the external `router`
  package, and `app.head` already exists via the `methods` loop in `lib/utils.js`, so the
  smallest diff is no diff.
- **Task 7** (query strings) correctly locates the lazy `req.query` getter in
  `lib/request.js` and `compileQueryParser` in `lib/utils.js`.
- **Task 6** is the one answer the GATE served instead of buying. It is substantively the
  same answer the control arm paid for: both say the repo contains no Router/Layer
  implementation and that matching, Layer, and `req.params` come from the external
  `router` package. No quality cost for that substitution.

One methodology note worth keeping: the first acceptance attempt cloned express *inside*
this repo, so every model call silently inherited this repo's `CLAUDE.md` as ancestor
context and cost $2.086. The driver now clones outside the checkout by default. Any future
comparison run must keep the target repo out of the RAL tree or the numbers are not
comparable.

## Status and next step

The GATE is implemented, tested, and does not regress cost or quality. The open item
carried over from the integration plan is unchanged: bucket vocabulary is still
hand-authored per repo (`vocab/`), and deriving candidate buckets from the index pack's
own directory/module and exported-symbol data is the next iteration.
