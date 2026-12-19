# kunfig

**Kun Chen's agentic engineering setup, on any machine - in one command.**

Sign in to a new machine, point your agent at this repo, and it installs the
whole stack. [Kun's dotfiles](https://github.com/kunchenguid/dotfiles) are
macOS-only and built on Nix; this installs the same tools, configs, and
keybindings the way each platform actually wants them. Four supported paths:

| Platform | Installer | Commands |
|---|---|---|
| **Windows (native)** | `install.ps1 -Mode native` | 1 |
| **Windows (WSL)** | `install.ps1 -Mode wsl` → `install/wsl.sh` | 2 |
| **Linux** (Debian/Ubuntu) | `bash install.sh` | 1 |
| **macOS** | `bash install.sh` | 1 |

Maybe twenty minutes, most of it downloads.

---

## What you get

```text
Infinitary  (macOS - Kun's desktop harness: one first mate, results as cards)

WezTerm  (rose-pine, Hack Nerd Font)
└── your shell  (zsh + starship, or PowerShell 7 + starship on native Windows)
    └── Herdr
        └── Claude Code running as FirstMate
            ├── Claude Code crewmates  (default; Pi, Codex, OpenCode also work)
            ├── Pi  (for non-Claude models; Kun's theme and Calm mode)
            ├── OpenCode
            ├── Treehouse worktrees
            ├── No Mistakes
            ├── gnhf  (overnight loops)
            └── AXI tools

/kun  - Kun's living knowledge base as an agent skill, refreshed daily
```

FirstMate is cloned from upstream and left unmodified.

**Why Claude Code and not Pi for the crew:** logging in to Claude *through Pi*
bills your Claude usage as extra usage rather than drawing from your
subscription. Claude Code (and Infinitary, which uses the Claude Agent SDK)
uses the subscription the compliant way. That is Kun's own split: Claude
through Claude Code, Pi for every other model. Change it any time in
`~/kun-agent-workspace/config/crew-harness`; re-running the installer keeps
your choice.

Plus the shell Kun actually works in: **zsh** with autosuggestions and syntax
highlighting (on native Windows: **PowerShell 7** with PSReadLine predictions,
the same ghost-text-plus-Ctrl+F feel), a **starship** prompt, **Neovim** with
**LazyVim**, and `rg` `fd` `fzf` `jq` `lazygit`.

**Infinitary** is installed on macOS only for now. Its Linux and Windows builds
exist (Windows is experimental and unsigned) - grab them from
[getinfinitary.com/downloads](https://getinfinitary.com/downloads/) if you want it there.

---

## Install

### Windows, native (no WSL)

Everything runs directly on Windows: Herdr went Windows-GA in v0.8.2, and
Treehouse, No Mistakes, Pi, OpenCode, gnhf, and the AXI tools all ship Windows
builds. FirstMate's harness scripts run under Git Bash.

Download this repo (green **Code** button → **Download ZIP**), unzip, open
PowerShell in the folder:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install.ps1 -Mode native
```

No Administrator needed, no restart. One honest caveat: FirstMate upstream
supports macOS/Linux; the native-Windows path works (Git Bash + the Windows
Herdr backend) but you are ahead of upstream's official support. The WSL mode
below is the conservative choice.

### Windows, WSL

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\install.ps1 -Mode wsl
```

Installs WSL Ubuntu, WezTerm, and the font (needs Administrator only if WSL
itself is missing). **Restart if it asks**, open **Ubuntu** once to pick a
username and password, then run the one line it printed:

```bash
bash '/mnt/c/Users/YOU/Downloads/kunfig/install/wsl.sh'
```

### Linux or macOS

On a fresh machine, no download needed:

```bash
curl -fsSL https://raw.githubusercontent.com/ElectricGamer61/kunfig/main/install.sh | bash
```

Or from a checkout: `bash install.sh`. Either way it detects your platform and
runs `install/linux.sh` (Debian/Ubuntu, apt) or `install/macos.sh`. **macOS
needs [Homebrew](https://brew.sh) first** - install it, then run the line above.

### Or just ask your agent

Open any agent on the new machine (the Claude app's Code tab works) and say:

```text
Set this machine up from github.com/ElectricGamer61/kunfig
```

The repo's `AGENTS.md` tells it how, including which steps to hand back to you.
Expect about 20 minutes. Your part:

- **macOS:** install Homebrew if it asks (one command, needs your password),
  and click Allow if macOS asks to let it install apps
- **Linux/WSL:** type your password once when sudo asks
- **At the end:** sign in to GitHub, Claude, and (on macOS) Infinitary

Months later, say **"update my kunfig setup"** - the same file covers updating.

### Then open WezTerm

```bash
claude            # sign in to Claude Code
firstmate         # launch Herdr in the FirstMate workspace
claude            # run it again inside Herdr: it becomes the first mate
quota             # live view of how much subscription you have left
```

On macOS you can skip the terminal entirely: open **Infinitary**, choose your
AI providers, and talk to its first mate there.

---

## Did it work?

```bash
~/.kunfig/verify.sh        # WSL / Linux / macOS
```

```powershell
& "$env:USERPROFILE\.kunfig\verify.ps1"   # native Windows
```

Checks every requirement and tells you exactly what is missing. The installers
run it for you at the end.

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

With Infinitary, use its [iPhone and iPad app](https://apps.apple.com/app/infinitary/id6838484382):
it reaches your machines over your own private network, with nothing else to
set up.

For the terminal route, [`docs/AWAY.md`](docs/AWAY.md) covers driving the fleet
from a phone: push notifications with ntfy, reaching the machine from any
network with Tailscale and Termius, and `/afk` so routine events stop
interrupting you. It includes a pre-departure checklist.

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

To see what is checked out and where each project stands, ask FirstMate for
`/bearings`.

---

## Changing your config

On WSL, Linux, and macOS the real files live in `~/.kunfig/home/`, symlinked
into your home directory - the same trick `mkOutOfStoreSymlink` does in Kun's
`home.nix`. Edit them and the change is live. No rebuild step.

On native Windows everything is a **copy**, not a symlink (Windows symlinks
need Developer Mode): edit in `~\.kunfig` and re-run
`install\windows.ps1` to re-apply.

| You edit | It changes |
|---|---|
| `home/.config/wezterm/wezterm.lua` | terminal on macOS/Linux (Kun's, with blur and dim-unfocused) |
| `home/.config/herdr/config.toml` | Herdr keybindings |
| `home/.pi/agent/` | Pi theme, Calm extension, settings, model overrides |
| `home/.claude/settings.json` | Claude Code theme and statusline (merged into your real settings, not linked - re-run the installer) |
| `home/AGENTS.md` | agent policy for Claude, Codex, **and** opencode at once |
| `home/.zshrc` | your shell on WSL/Linux/macOS (copy - re-run the installer) |
| `windows/Microsoft.PowerShell_profile.ps1` | your shell on native Windows (copy - re-run) |
| `windows/.wezterm.lua` | terminal on Windows, both modes (copy - re-run) |

Neovim is the stock [LazyVim](https://www.lazyvim.org/) starter, cloned fresh
on install and never written over an existing config. Customize it in place.

---

## Where this differs from Kun's dotfiles

Deliberate choices, not oversights.

- **No Nix.** apt/winget/Homebrew, nvm, and the upstream installers instead -
  whatever each platform actually uses.
- **LazyVim instead of Kun's hand-rolled Neovim config.** Batteries included
  (LSP, completion, treesitter) rather than his deliberately minimal setup.
- **Claude Code runs the crew by default, not Pi.** See "Why Claude Code and
  not Pi" above; Pi is still installed for non-Claude models.
- **No `cc` / `co` aliases.** In Kun's setup those are
  `claude --dangerously-skip-permissions` and `codex --full-auto`, which let an
  agent run any command unattended. `home/.zshrc` shows where to add them if you
  decide you want that.
- **Flat opacity instead of blur on Windows.** Kun's frosted background comes
  from `macos_window_background_blur`. Windows 11's equivalent is the Acrylic
  backdrop, but DWM swaps Acrylic to a washed-out flat render whenever the
  window loses focus (wezterm/wezterm#6979) with no override, so the Windows
  config uses plain opacity: less pretty, always legible. macOS keeps the real
  blur.
- **On WSL, code belongs on the Linux filesystem, not `/mnt/c`.** Working off
  the Windows drive from WSL is slow, breaks file permissions, and breaks file
  watchers. Clone into `~/kun-agent-workspace/projects/` rather than pointing
  agents at a folder in `C:\Users\...`. (On native Windows this concern
  disappears - everything is on `C:` by definition.)

---

## Before you run it

Every installer here pipes vendor install scripts from the network into a
shell: nvm, starship.rs, claude.ai, opencode.ai, herdr.dev, and Kun's own
treehouse and no-mistakes scripts (the PowerShell path uses their `.ps1`
equivalents). That is how those tools ship, but it is a real decision, and
several of them are one person's personal projects. The scripts are short and
commented - read them first if you want to know exactly what runs.

On Windows, No Mistakes registers a per-user Task Scheduler entry for its
daemon, and some Windows Defender versions have flagged its unsigned Go binary
as a false positive - if `no-mistakes` disappears after install, check
Defender's protection history before assuming the installer failed.

---

## Credits

Everything worth copying here is [Kun Chen's](https://github.com/kunchenguid).
The Herdr, WezTerm (macOS/Linux), and Pi configs are his files, unmodified.
This repo is the cross-platform plumbing around them.

His dotfiles are MIT No Attribution, so this is fine to copy and fork freely.

## License

MIT No Attribution. See [LICENSE](LICENSE).
