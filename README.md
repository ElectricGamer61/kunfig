# kunfig

**Kun Chen's agentic engineering setup, on Windows.**

[Kun's dotfiles](https://github.com/kunchenguid/dotfiles) are macOS, built on Nix
and Homebrew. They will not run on Windows. This is a port: the same tools, the
same configs, the same keybindings, installed the way Windows and Linux actually
want them.

Two commands. Maybe twenty minutes, most of it downloads.

---

## What you get

```text
WezTerm  (opens straight into Linux, rose-pine, Hack Nerd Font)
└── WSL Ubuntu
    └── Herdr
        └── Pi running as FirstMate
            ├── Pi crewmates
            ├── OpenCode
            ├── Claude Code
            ├── Treehouse worktrees
            ├── No Mistakes
            └── AXI tools
```

FirstMate is cloned from upstream, then patched: `firstmate/` adds **jcode** as a
verified harness, for crewmates and for FirstMate itself. See
[`firstmate/README.md`](firstmate/README.md) for how that lands on every install
and what to do when upstream moves under it.

Plus the shell Kun actually works in: **zsh** with autosuggestions and syntax
highlighting, a **starship** prompt, **Neovim** with his rose-pine config, and
`rg` `fd` `fzf` `jq` `lazygit`.

It also fixes two things WSL gets wrong out of the box: URLs now open in your
Windows browser (so OAuth logins actually complete), and the runtime libraries
Electron apps need are installed up front.

---

## Install

### 1. Windows

Download this repo (green **Code** button → **Download ZIP**) and unzip it.

Open the folder, **right-click PowerShell → Run as administrator**, then:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install.ps1
```

Installs WSL Ubuntu, WezTerm, and the font. **Restart if it asks.** Then open
**Ubuntu** from the Start menu once and pick a username and password.

> The password is new, just for Linux. Nothing appears while you type it. That
> is normal.

### 2. Linux

`install.ps1` prints the exact line to run. It looks like:

```bash
bash '/mnt/c/Users/YOU/Downloads/kunfig/install.sh'
```

It asks for that password once, then installs everything else on its own.

### 3. Open WezTerm

You land in Linux with the whole stack ready.

```bash
claude            # sign in to Claude Code
firstmate         # launch Herdr in the FirstMate workspace
pi                # start Pi, from inside Herdr
```

---

## Did it work?

```bash
~/.kunfig/verify.sh
```

Checks all 25 requirements and tells you exactly what is missing. `install.sh`
runs it for you at the end.

---

## How the workflow actually works

**Read this part.** Installing is the easy half. The setup is genuinely opaque
until someone draws the model for you, and every document inside it is written
for the agents reading them rather than for the person driving.

### FirstMate is a dispatcher, not a coder

It never writes your code. You talk to it like a manager: it breaks work into
tasks, picks a harness and model for each, spawns a **crewmate** to do the work,
supervises, and reports back.

Each crewmate works in its own git worktree under `~/.treehouse/` - a separate
checkout of your project. That is why several can run at once without colliding,
and why your real project folder never fills up with half-finished work.

### The loop

```text
you: "add invite links to sudoku-race"
  -> FirstMate opens a task, picks harness + model, spawns a crewmate
  -> the crewmate works in an isolated copy
  -> it opens a PR; tests run
  -> a gate: who approves the merge?
  -> merged, and reported back to you
```

Your job is the first line, and sometimes the gate. Everything in between is
not yours to drive.

### What you type

Almost all of it is plain English. The commands are few:

| | |
|---|---|
| plain English | "build X in norte", "fix the login bug" - this is 90% of it |
| `/bearings` | the catch-up: what needs you, what landed, what is running, what is queued |
| `/afk` | you are stepping away; routine updates get batched, only real decisions escalate |
| `/ahoy` | start of session |

`/bearings` is the one people miss. It is the answer to "so what did you do" -
run it instead of asking, and it writes a dated report to
`data/status-report-<date>.md` as well.

### The three knobs

Set per project in FirstMate's registry at `data/projects.md`.

1. **Delivery mode** - how work lands.
   `no-mistakes` (full pipeline, then a PR), `direct-PR` (a PR, no pipeline), or
   `local-only` (a clean local branch, no remote needed).

2. **`yolo`** - **who approves routine gates. This is the one that decides how
   often the fleet stops and waits for you.**
   Off (the default), the captain owns every ask-user finding, every PR merge,
   and every local merge approval. On a project where you are the only
   stakeholder that means work halts constantly, waiting on approvals you would
   almost always have given. On, FirstMate decides routine gates within your
   original request and accepted task criteria, and merges green work.
   It never becomes reckless: destructive, irreversible, and security-sensitive
   choices still escalate, anything that would materially expand the product or
   engineering contract still escalates, and a red PR is never merged.

3. **`config/crew-dispatch.json`** - which harness and model handles which kind
   of task. Worth editing to match where your subscription money actually is;
   routing planning to one provider and implementation to another is the point
   of the file.

### Where state lives

| | |
|---|---|
| `data/projects.md` | the project registry, including each project's modes |
| `data/<task-id>/` | one folder per task, with its report |
| `projects/<repo>` | your actual code |
| `config/wedge-alarm` | optional: push a stalled-supervisor alert to your phone |

Anything genuinely waiting on you is a **decision hold**, and `/bearings`
surfaces every one of them under Captain's Call. If that list is long and
nothing is running, the fleet is not stuck - it is waiting, and knob 2 is
usually why.

### Running it while away

[`docs/AWAY.md`](docs/AWAY.md) covers driving the fleet from a phone: push
notifications to your phone with ntfy, reaching the machine from any network
with Tailscale and Termius, and `/afk` so routine events stop interrupting you.
It includes a pre-departure checklist.

---

## Where your code lives

FirstMate keeps project clones in its own workspace:

```text
~/kun-agent-workspace/projects/<repo>
```

That is FirstMate's convention, not this repo's. It reads projects from there
and only crewmates change them.

The idiomatic way to add a project is to just ask FirstMate:

```text
clone kunchenguid/treehouse and tell me what it does. don't change anything.
```

It clones into `projects/` itself and dispatches a Scout.

Cloning by hand is deliberately not supported here. FirstMate keeps a project
registry at `data/projects.md` and writes to it as it clones; dropping a
checkout into `projects/` yourself leaves the registry out of sync, and
FirstMate will refuse to dispatch project work until you rebuild it.

If you have already cloned something by hand, tell FirstMate:

```text
rebuild the project registry from the cloned projects
```

For your own repositories, authenticate once and then just ask:

```bash
gh auth login
```

```text
clone my repo <name> and give me a tour. don't change anything.
```

To see what is currently checked out:

```bash
~/.kunfig/scripts/project-inventory.sh
```

Set `PROJECTS_DIR` to point the inventory somewhere else, or `FM_HOME` if you
run a secondmate with its own workspace.

---

## Changing your config

The real files live in `~/.kunfig/home/`, symlinked into your home directory,
the same trick `mkOutOfStoreSymlink` does in Kun's `home.nix`. Edit them and the
change is live. No rebuild step.

| You edit | It changes |
|---|---|
| `home/.config/nvim/` | Neovim |
| `home/.config/herdr/config.toml` | Herdr keybindings |
| `home/.claude/settings.json` | Claude Code theme and statusline |
| `home/AGENTS.md` | agent policy for Claude, Codex, **and** opencode at once |
| `home/.zshrc` | your shell (copy, not symlink - re-run `install.sh`) |
| `windows/.wezterm.lua` | terminal (copy - re-run `install.ps1`) |
| `firstmate/patches/` | the jcode harness FirstMate gets (re-run `firstmate/apply-overlay.sh`) |
| `firstmate/harness-registry/registry.json` | the harness adapter facts, and what the conformance suite checks |

---

## Where this differs from Kun's dotfiles

Deliberate choices, not oversights.

- **No Nix, no Homebrew.** apt, nvm, and the upstream installers instead.
- **`AGENTS.md` is adapted.** His engineering rules are kept. His personal
  writing-style rules are not. Edit it to taste.
- **No `cc` / `co` aliases.** In Kun's setup those are
  `claude --dangerously-skip-permissions` and `codex --full-auto`, which let an
  agent run any command unattended. `home/.zshrc` shows where to add them if you
  decide you want that.
- **Acrylic instead of opacity.** Kun's frosted background comes from
  `macos_window_background_blur`, which Windows does not have. Copying the
  opacity alone just makes the window see-through, so this uses the Windows 11
  Acrylic backdrop, which is the actual equivalent.
- **Code belongs on the Linux filesystem, not `/mnt/c`.** Working off the
  Windows drive from WSL is slow, breaks file permissions, and breaks file
  watchers. Clone into `~/kun-agent-workspace/projects/` rather than pointing
  agents at a folder in `C:\Users\...`.

---

## Before you run it

`install.sh` pipes seven installers from the network into a shell: nvm,
starship.rs, claude.ai, opencode.ai, herdr.dev, and two of Kun's install
scripts. That is how those tools ship, but it is a real decision, and four of
them are one person's personal projects. The script is short and commented -
read it first if you want to know exactly what runs.

---

## Credits

Everything worth copying here is [Kun Chen's](https://github.com/kunchenguid).
The Neovim and Herdr configs are his files, unmodified. This repo is just the
Windows plumbing around them.

His dotfiles are MIT No Attribution, so this is fine to copy and fork freely.

## License

MIT No Attribution. See [LICENSE](LICENSE).
