# Project agent memory

This file is the project's committed home for project-intrinsic agent knowledge: build, test, release, architecture, and sharp-edge notes that should travel with the code.

## What this repo is

Dennis's personal setup, installable on any machine by an agent: Kun Chen's
agentic-engineering stack (Herdr, Pi, FirstMate, Treehouse, No Mistakes, gnhf,
the AXI tools, Infinitary on macOS) plus Dennis's own configs. Vendored configs
live under `home/` and `windows/`; small scripts under `bin/` and `scripts/`.
`docs/UPSTREAM.md` lists every third-party thing the installers fetch.

## Setting up a new device

When asked to set this machine up from kunfig (or "download everything"):

1. **macOS only - Homebrew first.** If `brew` is missing (also check
   `/opt/homebrew/bin/brew`), the human must install it, because it needs
   their password. Give them this and wait:
   `/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"`
2. **Run the installer in the background.** It takes about 20 minutes, longer
   than a foreground command's time limit; quiet stretches are downloads, so
   never kill and restart it.
   - macOS, Linux (Debian/Ubuntu), WSL:
     `curl -fsSL https://raw.githubusercontent.com/ElectricGamer61/kunfig/main/install.sh | bash`
     (or `bash install.sh` from a checkout; it dispatches itself)
   - Native Windows: `Set-ExecutionPolicy -Scope Process Bypass; .\install.ps1 -Mode native`
3. **Prompts are the human's.** Linux and WSL ask for the sudo password once;
   macOS may ask to allow installing apps (Infinitary, WezTerm). Never ask for,
   type, or handle a password yourself - tell the human what to answer.
4. **Verify.** The installer ends by running `verify.sh` (`verify.ps1` on
   Windows). Fix every `FAIL`/`MISS` line before reporting done; `NOTE` lines
   are optional. Re-running the installer is always safe.
5. **Hand over the sign-ins** - trust decisions by design: `gh auth login`,
   signing in to `claude`, and on macOS opening Infinitary and choosing
   providers. Pi, if used, also asks for trust and `/login`.

### Updating an existing machine

Re-run the installer (step 2): it pulls the latest kunfig and FirstMate and
re-applies configs. It does not upgrade tools already installed, so then run
these one at a time, checking each still works before the next:
`brew update && brew upgrade` (macOS), `npm update -g`, `herdr update`,
`treehouse update`, `no-mistakes update`, `pi update --self`,
`npx skills update -g -y`. Then re-run `herdr integration install pi`, since
herdr updates can change the integration.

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
