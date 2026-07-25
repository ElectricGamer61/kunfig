# kunfig - zsh configuration
# The live ~/.zshrc is a copy of this file. Edit here, then re-run install.sh,
# or just edit ~/.zshrc directly if you prefer.

export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"
export EDITOR=nvim

# WSL has no native browser. wslview hands URLs to the Windows default
# browser, which is what OAuth logins (codex, gh, herdr) need to complete.
export BROWSER="$HOME/.local/bin/wslview"

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"

# Ghost text from your history. Ctrl+F accepts the suggestion.
[ -f /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ] && \
  . /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
bindkey '^f' autosuggest-accept

# Commands turn green when they resolve to something real. Sourced last on
# purpose - this plugin has to wrap everything defined before it.
[ -f /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ] && \
  . /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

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
alias projects="cd ~/projects"
alias kunfig="cd ~/.kunfig"

# Kun's dotfiles also alias `cc` to `claude --dangerously-skip-permissions` and
# `co` to `codex --full-auto`. They are left out here on purpose: they let an
# agent run any command without asking you first. Add them yourself if you
# want that tradeoff, once you know what it means.

command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"
