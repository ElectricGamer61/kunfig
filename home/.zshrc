# kunfig - zsh configuration (WSL, Linux, and macOS)
# The live ~/.zshrc is a copy of this file. Edit here, then re-run the
# installer, or just edit ~/.zshrc directly if you prefer.

# Homebrew (macOS): Apple Silicon keeps it in /opt/homebrew, Intel in
# /usr/local. Without this, nothing brew installed is on PATH in a new shell.
for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
  [ -x "$b" ] && eval "$("$b" shellenv)" && break
done

export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"
export EDITOR=nvim

# WSL only: WSL has no native browser. wslview hands URLs to the Windows
# default browser, which is what OAuth logins (codex, gh, herdr) need to
# complete. Linux and macOS open browsers natively, so the guard skips it.
[ -x "$HOME/.local/bin/wslview" ] && export BROWSER="$HOME/.local/bin/wslview"

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"

# Ghost text from your history. Ctrl+F accepts the suggestion.
# (apt path first, then Homebrew's.)
for f in /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
         /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
         /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
  [ -f "$f" ] && . "$f" && break
done
bindkey '^f' autosuggest-accept

# Commands turn green when they resolve to something real. Sourced last on
# purpose - this plugin has to wrap everything defined before it.
for f in /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
         /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
         /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
  [ -f "$f" ] && . "$f" && break
done

# git
alias ..="cd .."
alias add="git add ."
alias push="git push"
alias pull="git pull"
alias m="git switch main"
alias lg="lazygit"

# workflow
alias firstmate="cd ~/kun-agent-workspace && herdr"
alias fm="cd ~/kun-agent-workspace"
alias projects="cd ~/kun-agent-workspace/projects"
alias kunfig="cd ~/.kunfig"
alias quota="quota-axi --tui"   # live subscription quota, q to quit

# Kun's dotfiles also alias `cc` to `claude --dangerously-skip-permissions` and
# `co` to `codex --full-auto`. They are left out here on purpose: they let an
# agent run any command without asking you first. Add them yourself if you
# want that tradeoff, once you know what it means.

command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"
