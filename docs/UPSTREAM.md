# Upstream sources

Everything the installers fetch, and where it comes from. This repo vendors
configuration only. Every tool is downloaded from its own upstream at install
time, so you get current versions rather than whatever was current when this
was written.

## Piped into a shell

These are fetched over the network and executed. Several are one person's
personal projects. Read the installer for your platform if you want to see
exactly where each one is called.

| Tool | POSIX source | Native Windows source |
|---|---|---|
| nvm | `raw.githubusercontent.com/nvm-sh/nvm` (pinned to v0.40.1) | - (winget `OpenJS.NodeJS.LTS` instead) |
| Starship | `starship.rs/install.sh` | winget `Starship.Starship` |
| Claude Code | `claude.ai/install.sh` (Anthropic) | npm `@anthropic-ai/claude-code` |
| OpenCode | `opencode.ai/install` | npm `opencode-ai` |
| Herdr | `herdr.dev/install.sh` | `herdr.dev/install.ps1` (Windows GA since v0.8.2) |
| Treehouse | `kunchenguid.github.io/treehouse/install.sh` | `kunchenguid.github.io/treehouse/install.ps1` |
| No Mistakes | `raw.githubusercontent.com/kunchenguid/no-mistakes` (`docs/install.sh`) | same repo, `docs/install.ps1` (registers a per-user Task Scheduler daemon) |

## Cloned with git

| Repo | Source | Lands in |
|---|---|---|
| FirstMate | `kunchenguid/firstmate` | `~/kun-agent-workspace` |

FirstMate is the one clone this repo modifies after fetching it.
`firstmate/apply-overlay.sh` rebuilds a `kunfig/jcode-harness` branch from
`origin/main` and replays `firstmate/patches/` onto it, adding jcode as a
verified harness. Upstream is never written to; the branch is local. A series
that no longer applies leaves FirstMate on plain `main` and says so, rather than
half-patching it. `firstmate/README.md` owns the full contract and the refresh
procedure; `firstmate/patches/BASE` records the upstream commit it was last
verified against.

## npm, installed globally

On POSIX platforms, installed with `--ignore-scripts`. If a package needs its
postinstall to produce a working binary, the installer retries that one package
with scripts enabled and prints a warning, rather than leaving a broken command
behind.

- `@earendil-works/pi-coding-agent`
- `gnhf`
- `gh-axi`
- `chrome-devtools-axi`
- `lavish-axi`
- `tasks-axi`
- `quota-axi`
- native Windows also: `opencode-ai`, `@anthropic-ai/claude-code`

## apt

`git` `jq` `curl` `unzip` `ca-certificates` `gnupg` `build-essential` `ripgrep`
`fd-find` `fzf` `neovim` `zsh` `zsh-autosuggestions` `zsh-syntax-highlighting`
`lazygit` `gh`

`lazygit` is not in every Ubuntu release. If apt does not have it, `install.sh`
pulls the upstream release tarball into `~/.local/bin` instead.

## Windows (both modes)

| Thing | Source |
|---|---|
| WSL + Ubuntu (WSL mode only) | `wsl --install -d Ubuntu` |
| WezTerm | winget, `wez.wezterm` |
| Hack Nerd Font | `ryanoasis/nerd-fonts` latest release |
| Git for Windows (native mode; provides Git Bash) | winget, `Git.Git` |
| PowerShell 7, Python 3.13, gh, jq, ripgrep, fd, fzf, lazygit, Neovim, Node LTS (native mode) | winget, each from its official package |

## macOS

Homebrew (required, not installed for you): `git gh jq ripgrep fd fzf lazygit
neovim starship zsh-autosuggestions zsh-syntax-highlighting node`, plus casks
`wezterm` and `font-hack-nerd-font`.

## Config files vendored in this repo

Taken from [`kunchenguid/dotfiles`](https://github.com/kunchenguid/dotfiles),
MIT No Attribution:

- `home/.config/nvim/` - unmodified
- `home/.config/herdr/config.toml` - unmodified
- `home/.claude/settings.json` - unmodified
- `home/AGENTS.md` - adapted; his engineering rules kept, personal
  writing-style rules dropped

Written for this repo:

- `home/.zshrc` - his `home.nix` zsh block, translated out of Nix (WSL, Linux, macOS)
- `home/.config/starship.toml` - his `home.nix` starship block, same
- `windows/.wezterm.lua` - his `wezterm.lua`, ported to Windows (both modes)
- `windows/Microsoft.PowerShell_profile.ps1` - the `.zshrc`, translated to
  PowerShell 7 + PSReadLine for native Windows

## Other repos in his ecosystem

Not installed by this setup, but part of the same world:

- `kunchenguid/axi` - the design principles the AXI tools follow
- `kunchenguid/dotfiles-mac-nix` - companion to his reproducible-Mac post
- `ogulcancelik/herdr` - Herdr itself
- `earendil-works/pi` - Pi itself

## If a source disappears

`install.sh` warns and continues rather than dying, so you end up with a partial
setup and a `verify.sh` run that names exactly which tool is missing.

For a stricter guarantee, pin versions and verify checksums instead of always
taking latest. More robust, more maintenance.
