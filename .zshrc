# zmodload zsh/zprof

#
# Zinit
#
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"
if [[ ! -f ${ZINIT_HOME}/zinit.zsh ]]; then
    mkdir -p "${ZINIT_HOME:h}"
    if ! git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"; then
        print -P "%F{red}zinit clone failed - skipping plugin setup for this session%f" >&2
        return
    fi
fi

if [[ ! -f ${ZINIT_HOME}/zinit.zsh ]]; then
    print -P "%F{red}zinit.zsh not found - skipping plugin setup for this session%f" >&2
    return
fi

source "${ZINIT_HOME}/zinit.zsh"

#
# mise: per-user CLI tools, see ~/.config/mise/config.toml
# The shims (for non-interactive shells) are added to $PATH in .zprofile.
# ~/.local/bin is added here too, because non-login shells (exec zsh, some
# editor terminals) don't read .zprofile and would otherwise not find mise.
#
typeset -gU path
path=($HOME/.local/bin(N) $path)
if (( ${+commands[mise]} )); then
    eval "$(mise activate zsh)"
fi

# Source a tool's generated init script, regenerating the cached copy only
# when it is missing or the tool's binary is newer than the cache.
#   _cached_init <tool> <command...>
_cached_init() {
    local tool=$1 file="${ZSH_CACHE_DIR}/init/$1.zsh"; shift
    (( ${+commands[$tool]} )) || return 0
    if [[ ! -s $file || ${commands[$tool]:A} -nt $file ]]; then
        mkdir -p "${file:h}"
        "$@" >| "$file" 2>/dev/null || { rm -f "$file"; return 0; }
    fi
    source "$file"
}

# Same idea for completion functions; the directory is added to $fpath
# before compinit runs further down.
#   _cached_completion <tool> <command...>
_cached_completion() {
    local tool=$1 file="${ZSH_CACHE_DIR}/completions/_$1"; shift
    (( ${+commands[$tool]} )) || return 0
    if [[ ! -s $file || ${commands[$tool]:A} -nt $file ]]; then
        mkdir -p "${file:h}"
        "$@" >| "$file" 2>/dev/null || rm -f "$file"
    fi
}
fpath=("${ZSH_CACHE_DIR}/completions" $fpath)

#
# General settings
#
setopt auto_cd
setopt auto_pushd
setopt pushd_ignore_dups
setopt pushdminus

#
# History
#
HISTFILE=$HOME/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt append_history
setopt extended_history
setopt inc_append_history
setopt hist_expire_dups_first
setopt hist_ignore_dups
setopt hist_ignore_space
setopt inc_append_history
setopt share_history

#
# FZF
#
export FZF_DEFAULT_COMMAND="fd --type f --hidden --follow --exclude .git --exclude .idea"
export FZF_CTRL_T_COMMAND="${FZF_DEFAULT_COMMAND}"
export FZF_ALT_C_COMMAND="fd -t d ."
export FZF_CTRL_T_OPTS="--preview '(bat --style=numbers,changes --wrap never --color always {} 2> /dev/null || cat {} || tree -C {}) 2> /dev/null | head -200' --bind '?:toggle-preview' --bind 'enter:execute(vim {+} < /dev/tty)+abort'"
export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window down:5:hidden:wrap --bind '?:toggle-preview' --bind 'ctrl-y:execute-silent(echo -n {2..} | clip.exe)+abort' --color header:italic --header 'Press CTRL-Y to copy command into clipboard'"

#
# Colors: use the $fg[color]/$bg[color] arrays from OMZL::spectrum.zsh
# (loaded below) instead of hand-rolled ANSI exports, e.g. $fg[red].
#

#
# Prompt (not cached: oh-my-posh sets up per-session state on init)
#
if (( ${+commands[oh-my-posh]} )); then
    eval "$(oh-my-posh init zsh --config ${HOME}/.zsh/themes/theme.omp.json)"
fi

#
# Oh My Zsh libs
# https://github.com/ohmyzsh/ohmyzsh/tree/master/lib
#
zinit light-mode for \
    OMZL::clipboard.zsh \
    OMZL::completion.zsh \
    OMZL::correction.zsh \
    OMZL::functions.zsh \
    OMZL::git.zsh \
    OMZL::grep.zsh \
    OMZL::key-bindings.zsh \
    OMZL::spectrum.zsh \
    OMZL::termsupport.zsh

#
# Programs (installed by mise): shell integration and completions
#
(( ${+commands[bat]} )) && export MANPAGER="bat --plain"
_cached_init fzf fzf --zsh
_cached_init zoxide zoxide init zsh

_cached_completion bat bat --completion zsh
_cached_completion delta delta --generate-completion zsh
_cached_completion doggo doggo completions zsh
_cached_completion fd fd --gen-completions zsh
_cached_completion glow glow completion zsh
_cached_completion rg rg --generate complete-zsh

#
# Missing completions for plugins
#
zinit as'completion' depth'1' wait'0a' lucid for \
    https://raw.githubusercontent.com/bootandy/dust/refs/heads/master/completions/_dust

#
# Oh My Zsh plugins
# https://github.com/ohmyzsh/ohmyzsh/tree/master/plugins
#
zinit wait'0b' lucid light-mode for \
    OMZP::catimg \
    OMZP::command-not-found \
    OMZP::extract \
    OMZP::safe-paste

# macOS has its own Keychain-backed ssh-agent
if [[ "$SYSTEM" == "Linux" ]]; then
    zinit wait'0b' lucid light-mode for OMZP::ssh-agent
fi

# systemd plugin only makes sense where systemd actually runs
if [[ -d /run/systemd/system ]]; then
    zinit wait'0b' lucid light-mode for OMZP::systemd
fi

#
# Plugins
#
zinit depth'1' wait'0b' lucid light-mode for \
    id-as'alias-tips' \
        @djui/alias-tips \
    id-as'toggle-command-prefix' \
        @xPMo/zsh-toggle-command-prefix

zinit depth'1' wait'0c' lucid light-mode for \
    id-as'fast-syntax-highlighting' \
        @zdharma-continuum/fast-syntax-highlighting \
    id-as'zsh-autosuggestions' \
        atload'!_zsh_autosuggest_start' \
        @zsh-users/zsh-autosuggestions

zinit depth'1' wait'0c' lucid light-mode for \
    id-as'zsh-completions' \
        blockf \
        atpull'zinit creinstall -q .' \
        atload'zicompinit; zicdreplay' \
        @zsh-users/zsh-completions

#
# Safety net: guarantee compinit runs and all completions registered by
# the zinit blocks above (including any that finished after the
# zsh-completions plugin's own atload) actually get picked up.
# skip_global_compinit=1 in .zshenv means nothing else calls this for us.
#
autoload -Uz compinit
compinit
zinit cdreplay -q

#
# Disable highlighting of text pasted into the command line
#
zle_highlight=('paste:none')

#
# Settings
#
autoload -U url-quote-magic
zle -N self-insert url-quote-magic

[[ "$SYSTEM" == "Linux" ]] && zstyle :omz:plugins:ssh-agent agent-forwarding yes
zstyle :omz:plugins:ssh-agent lazy yes
zstyle ':bracketed-paste-magic' active-widgets '.self-*'

#
# Aliasses
#
if command -v lsd > /dev/null 2>&1; then
    alias ls='lsd'
    alias ll='lsd -alFhg --header --date +"%d %b %Y %T" --git'
fi

#
# Functions
#
[[ -f ${HOME}/.zsh/functions.zsh ]] && source ${HOME}/.zsh/functions.zsh

# https://wiki.archlinux.org/index.php/zsh#Persistent_rehash
zstyle ':completion:*' rehash true

# Welcome (skipped while the installer warms up zinit)
if [[ -z $DOTFILES_NO_WELCOME ]] && type "cowsay" > /dev/null; then
    if type "fortune" > /dev/null; then
        if type "clear" > /dev/null; then
            clear
        fi

        fortune -s | cowsay -W 80 -f moose -y
        echo -e "${fg[red]}Host:\t\t\t${fg[cyan]}$HOST${reset_color}"
        echo -ne "${fg[red]}Today is:\t\t${fg[cyan]}$(date)${reset_color}\n"
        echo -e "${fg[red]}Kernel Information: \t${fg[cyan]}$(uname -smr)${reset_color}"
        echo -ne "${fg[red]}Uptime is: \t${fg[cyan]}"; upinfo; echo "${reset_color}"
    fi
fi

#
# Machine-specific settings, not part of the dotfiles repository
#
[[ -f ${HOME}/.zshrc.local ]] && source ${HOME}/.zshrc.local

# zprof

