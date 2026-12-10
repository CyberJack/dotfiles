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
typeset -gU path fpath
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
        _zcomp_stale=1  # new completion file: compinit must rescan $fpath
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
setopt interactive_comments  # allow `# comments` in pasted commands

#
# History
#
HISTFILE=$HOME/.zsh_history
# HISTSIZE > SAVEHIST leaves room for hist_expire_dups_first to drop
# duplicates before unique entries when the file is trimmed.
HISTSIZE=50000
SAVEHIST=40000
setopt extended_history
setopt hist_expire_dups_first
setopt hist_ignore_dups
setopt hist_ignore_space
setopt hist_reduce_blanks
setopt hist_find_no_dups  # skip duplicates when searching history
setopt hist_verify        # show !! / !$ expansions before running them
setopt share_history  # implies appending; don't combine with inc_append_history

#
# FZF
#
export FZF_DEFAULT_COMMAND="fd --type f --hidden --follow --exclude .git --exclude .idea"
export FZF_CTRL_T_COMMAND="${FZF_DEFAULT_COMMAND}"
export FZF_ALT_C_COMMAND="fd -t d ."
export FZF_CTRL_T_OPTS="--preview '(bat --style=numbers,changes --wrap never --color always {} 2> /dev/null || cat {} || tree -C {}) 2> /dev/null | head -200' --bind '?:toggle-preview' --bind 'enter:execute(vim {+} < /dev/tty)+abort'"
if [[ $OSTYPE == darwin* ]]; then
    _fzf_clip=pbcopy
elif (( ${+commands[clip.exe]} )); then
    _fzf_clip=clip.exe
elif (( ${+commands[wl-copy]} )); then
    _fzf_clip=wl-copy
else
    _fzf_clip='xclip -selection clipboard'
fi
export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window down:5:hidden:wrap --bind '?:toggle-preview' --bind 'ctrl-y:execute-silent(echo -n {2..} | ${_fzf_clip})+abort' --color header:italic --header 'Press CTRL-Y to copy command into clipboard'"
unset _fzf_clip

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
    OMZL::functions.zsh \
    OMZL::grep.zsh \
    OMZL::key-bindings.zsh \
    OMZL::spectrum.zsh \
    OMZL::termsupport.zsh

#
# Programs (installed by mise): shell integration and completions
#
# col strips man's overstrike formatting so bat can highlight the page itself
if (( ${+commands[bat]} )); then
    export MANPAGER="sh -c 'col -bx | bat -l man -p'"
    export MANROFFOPT="-c"
fi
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
# Loaded synchronously (not turbo): these only add files to $fpath, which is
# cheap, and compinit below must see them.
zinit as'completion' for \
    https://raw.githubusercontent.com/bootandy/dust/refs/heads/master/completions/_dust

zinit depth'1' light-mode for \
    id-as'zsh-completions' \
        blockf \
        atpull'zinit creinstall -q .' \
        @zsh-users/zsh-completions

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

#
# Completion system: initialised exactly once, here. All completion sources
# ($fpath entries) are in place by now; turbo plugins loaded later call the
# real compdef directly. skip_global_compinit=1 in .zshenv means nothing
# else calls this for us.
#
# The full check (rescan $fpath + compaudit) runs when the dump is missing,
# older than a day, or a new completion file was generated above; otherwise
# the dump is loaded as-is with -C.
#
autoload -Uz compinit
() {
    local dump="${ZDOTDIR:-$HOME}/.zcompdump"
    local -a fresh=( $dump(N.mh-24) )
    if (( ${#fresh} && ! ${+_zcomp_stale} )); then
        compinit -C -d "$dump"
    else
        compinit -d "$dump"
        touch "$dump"  # compinit leaves an unchanged dump untouched
    fi
    [[ -s $dump.zwc && $dump.zwc -nt $dump ]] || zcompile "$dump"
}
unset _zcomp_stale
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
if (( ${+commands[lsd]} )); then
    alias ls='lsd'
    alias ll='lsd -alFhg --header --date +"%d %b %Y %T" --git'
fi

#
# Functions
#
[[ -f ${HOME}/.zsh/functions.zsh ]] && source ${HOME}/.zsh/functions.zsh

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

