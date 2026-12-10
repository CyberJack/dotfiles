#!/usr/bin/env zsh
# vim:syntax=zsh
# vim:filetype=zsh

# The host name is available as zsh's built-in $HOST; no need to fork hostname(1)

# Only force en_US.UTF-8 if it's actually installed (minimal Docker/WSL
# images often lack it, which makes every locale-aware tool warn/fail).
# macOS always ships it, so skip the locale -a | grep there.
if [[ $OSTYPE == darwin* ]] || locale -a 2>/dev/null | grep -qi '^en_US\.utf8$\|^en_US\.UTF-8$'; then
  export LC_ALL=en_US.UTF-8
  export LANG=en_US.UTF-8
elif locale -a 2>/dev/null | grep -qi '^C\.utf8$\|^C\.UTF-8$'; then
  export LC_ALL=C.UTF-8
  export LANG=C.UTF-8
fi

export GOPATH=$HOME/go

# eliminates duplicates in *paths
typeset -gU cdpath fpath path

# Homebrew (macOS), if installed. Checked as a file test rather than
# `command -v brew` since brew's own bin dir isn't on $PATH yet at this point.
# Done before building $path below so mise's tools take precedence.
for __brew_prefix in /opt/homebrew /usr/local; do
  if [[ -x "${__brew_prefix}/bin/brew" ]]; then
    # Cache the shellenv output; regenerated when brew itself is updated.
    __brew_env="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init/brew.zsh"
    if [[ ! -s $__brew_env || ${__brew_prefix}/bin/brew -nt $__brew_env ]]; then
      mkdir -p "${__brew_env:h}"
      "${__brew_prefix}/bin/brew" shellenv zsh >| "$__brew_env" 2>/dev/null || rm -f "$__brew_env"
    fi
    if [[ -s $__brew_env ]]; then
      source "$__brew_env"
    else
      eval "$(${__brew_prefix}/bin/brew shellenv)"
    fi
    unset __brew_env
    fpath=("${__brew_prefix}/share/zsh/site-functions" $fpath)
    break
  fi
done
unset __brew_prefix

# Zsh search path for executable
path=(
  $HOME/{,s}bin(N)
  $HOME/.local/bin
  ${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims
  $GOPATH/bin
  /opt/{homebrew,local}/{,s}bin(N)
  /usr/local/{,s}bin(N)
  /usr/games(N)
  $path
)

fpath=(
  $HOME/.zsh/completions
  $fpath
)

# Editor
export VISUAL=vim
export EDITOR=$VISUAL

# Setup ZSH cache directory
export ZSH_CACHE_DIR="$HOME/.cache/zsh"
if [[ ! -d "$ZSH_CACHE_DIR" ]]; then
  mkdir -p "$ZSH_CACHE_DIR"
  chmod 0700 "$ZSH_CACHE_DIR"
fi

# XDG
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_STATE_HOME="$HOME/.local/state"

export ZSH_DISABLE_COMPFIX=true
