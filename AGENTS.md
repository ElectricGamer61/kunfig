# Project agent memory

This file is the project's committed home for project-intrinsic agent knowledge: build, test, release, architecture, and sharp-edge notes that should travel with the code.

## What this repo is

A Windows/WSL installer for one person's agentic-engineering setup. `install.ps1`
does the Windows half, `install.sh` the Linux half, `verify.sh` checks the
result. Almost everything else is a vendored config under `home/` and `windows/`
or a small script under `bin/` and `scripts/`. `docs/UPSTREAM.md` lists every
third-party thing the installers fetch.

## Sharp edges

- **`install.sh` must stay re-runnable.** Every step checks before it installs
  and backs up anything it replaces. Preserve that when adding steps.
- **FirstMate is the one clone this repo modifies.** `firstmate/apply-overlay.sh`
  rebuilds a local `kunfig/jcode-harness` branch on the FirstMate checkout and
  replays `firstmate/patches/` onto it. It owns the update, so **do not put a
  `git pull` back into `install.sh`'s FirstMate step** - after the first install
  that checkout is not on a tracking branch. `firstmate/README.md` owns the full
  contract, why it is a replayed series rather than vendored file copies, and
  the refresh procedure for when upstream drifts.
- **Line endings are load-bearing.** `.gitattributes` pins `*.sh` and `*.patch`
  to LF; a CRLF shell script fails with `bad interpreter: /bin/bash^M` and a
  CRLF patch is rejected by `git am`.

## Tests

There is no repo-wide runner. `firstmate/run-tests.sh` covers the FirstMate
overlay and the harness registry, and includes `bash -n` over every `.sh` in the
repo. It needs `jq`. Suites needing a FirstMate checkout skip rather than fail
when none is reachable, so a green run on a bare machine is weaker than one on
the captain's - read the `skipped` count.

## Maintaining this file

Keep this file for knowledge useful to almost every future agent session in this project.
Do not repeat what the codebase already shows; point to the authoritative file or command instead.
Prefer rewriting or pruning existing entries over appending new ones.
When updating this file, preserve this bar for all agents and keep entries concise.
