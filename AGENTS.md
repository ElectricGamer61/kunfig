# Project agent memory

This file is the project's committed home for project-intrinsic agent knowledge: build, test, release, architecture, and sharp-edge notes that should travel with the code.

## What this repo is

Dennis's personal setup, installable on any machine by an agent: Kun Chen's
agentic-engineering stack (Herdr, Pi, FirstMate, Treehouse, No Mistakes, gnhf,
the AXI tools, Infinitary on macOS) plus Dennis's own configs. Vendored configs
live under `home/` and `windows/`; small scripts under `bin/` and `scripts/`.
`docs/UPSTREAM.md` lists every third-party thing the installers fetch.

## Setting up a new device

When asked to set this machine up from kunfig:

1. Detect the platform and run its installer. Each is re-runnable.
   - macOS: Homebrew must exist first (https://brew.sh - it also brings git).
     Then `bash install.sh`, or with no checkout:
     `curl -fsSL https://raw.githubusercontent.com/ElectricGamer61/kunfig/main/install.sh | bash`
   - Linux (Debian/Ubuntu) or WSL: same command; it dispatches itself.
   - Native Windows: `Set-ExecutionPolicy -Scope Process Bypass; .\install.ps1 -Mode native`
2. Linux and WSL ask for the sudo password once. That prompt is the human's to
   answer; never ask for or handle the password yourself.
3. The installer runs `verify.sh` (`verify.ps1` on Windows) at the end. Fix any
   `FAIL`/`MISS` line before reporting done; `NOTE` lines are optional.
4. Hand these to the human - they are sign-ins and trust decisions by design:
   `gh auth login`, signing in to `claude`, and on macOS opening Infinitary
   and choosing providers. Pi, if used, also asks for trust and `/login`.

Projects are not part of this repo (it is public). On a new device, ask
FirstMate or Infinitary to clone them from GitHub. Repos with no remote must be
copied from the old machine by hand.

## Sharp edges

- **Installers must stay re-runnable.** Every step checks before it installs and
  backs up anything it replaces. FirstMate's `config/backend` and
  `config/crew-harness` are written only when absent, so a re-run never resets
  a choice the user made since. Preserve both properties when adding steps.
- **FirstMate stays stock upstream.** It is cloned from `kunchenguid/firstmate`
  and fast-forwarded on re-runs when clean, so every install gets the current
  official version. Do not patch, fork, or overlay it - that broke on every
  upstream change when this repo tried it.
- **This repo is public.** Configs are symlinked into it on macOS/Linux/WSL, so
  tools write runtime files back into the tree. `.gitignore` excludes herdr
  logs/sessions and Pi's auth, Calm state, and herdr hook. Never link a
  *tracked* file that tools write machine-specific data into - that is why
  `~/.claude/settings.json` is merged with `jq`, not linked (herdr and the AXI
  tools add hooks with absolute home paths). Never commit personal data
  (projects, notes, ideas), and never `git add -A` inside `~/.kunfig`.
- **Native Windows copies instead of linking** (symlinks need Developer Mode),
  and the Claude desktop app's sandbox can redirect AppData writes - check real
  paths from outside it (e.g. via WSL `/mnt/c/...`) before trusting a result.
- **Line endings are load-bearing.** `.gitattributes` pins `*.sh` to LF; a CRLF
  shell script fails with `bad interpreter: /bin/bash^M`.

## Tests

No test runner. Before committing: `bash -n` every `*.sh`, and parse every
`*.ps1` with `[System.Management.Automation.Language.Parser]::ParseFile`. Real
verification is running the installer on the target platform, then `verify.sh`.

## Maintaining this file

Keep this file for knowledge useful to almost every future agent session in this project.
Do not repeat what the codebase already shows; point to the authoritative file or command instead.
Prefer rewriting or pruning existing entries over appending new ones.
When updating this file, preserve this bar for all agents and keep entries concise.
