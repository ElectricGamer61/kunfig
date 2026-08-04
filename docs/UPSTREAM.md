# Upstream sources

Everything `install.sh` and `install.ps1` fetch, and where it comes from.
This repo vendors configuration only. Every tool is downloaded from its own
upstream at install time, so you get current versions rather than whatever was
current when this was written.

## Piped into a shell

These are fetched over the network and executed. Four of them are one person's
personal projects. Read `install.sh` if you want to see exactly where each one
is called.

| Tool | Source |
|---|---|
| nvm | `raw.githubusercontent.com/nvm-sh/nvm` (pinned to v0.40.1) |
| Starship | `starship.rs/install.sh` |
| Claude Code | `claude.ai/install.sh` (Anthropic) |
| OpenCode | `opencode.ai/install` |
| Herdr | `herdr.dev/install.sh` |
| Treehouse | `kunchenguid.github.io/treehouse/install.sh` |
| No Mistakes | `raw.githubusercontent.com/kunchenguid/no-mistakes` |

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

Installed with `--ignore-scripts`. If a package needs its postinstall to produce
a working binary, `install.sh` retries that one package with scripts enabled and
prints a warning, rather than leaving a broken command behind.

- `@earendil-works/pi-coding-agent`
- `gh-axi`
- `chrome-devtools-axi`
- `lavish-axi`
- `tasks-axi`
- `quota-axi`

## apt

`git` `jq` `curl` `unzip` `ca-certificates` `gnupg` `build-essential` `ripgrep`
`fd-find` `fzf` `neovim` `zsh` `zsh-autosuggestions` `zsh-syntax-highlighting`
`lazygit` `gh`

`lazygit` is not in every Ubuntu release. If apt does not have it, `install.sh`
pulls the upstream release tarball into `~/.local/bin` instead.

## Windows

| Thing | Source |
|---|---|
| WSL + Ubuntu | `wsl --install -d Ubuntu` |
| WezTerm | winget, `wez.wezterm` |
| Hack Nerd Font | `ryanoasis/nerd-fonts` latest release |

## Config files vendored in this repo

Taken from [`kunchenguid/dotfiles`](https://github.com/kunchenguid/dotfiles),
MIT No Attribution:

- `home/.config/nvim/` - unmodified
- `home/.config/herdr/config.toml` - unmodified
- `home/.claude/settings.json` - unmodified
- `home/AGENTS.md` - adapted; his engineering rules kept, personal
  writing-style rules dropped

Written for this repo:

- `home/.zshrc` - his `home.nix` zsh block, translated out of Nix
- `home/.config/starship.toml` - his `home.nix` starship block, same
- `windows/.wezterm.lua` - his `wezterm.lua`, ported to Windows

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
