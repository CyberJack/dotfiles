#!/usr/bin/env zsh
# vim:syntax=zsh
# vim:filetype=zsh

# $HOSTNAME is already a built-in zsh parameter; no need to fork hostname(1)

# Only force en_US.UTF-8 if it's actually installed (minimal Docker/WSL
# images often lack it, which makes every locale-aware tool warn/fail).
if locale -a 2>/dev/null | grep -qi '^en_US\.utf8$\|^en_US\.UTF-8$'; then
  export LC_ALL=en_US.UTF-8
  export LANG=en_US.UTF-8
elif locale -a 2>/dev/null | grep -qi '^C\.utf8$\|^C\.UTF-8$'; then
  export LC_ALL=C.UTF-8
  export LANG=C.UTF-8
fi

export GOPATH=$HOME/go

# eliminates duplicates in *paths
typeset -gU cdpath fpath path

# Zsh search path for executable
path=(
  $HOME/{,s}bin(N)
  $GOPATH/bin
  /opt/{homebrew,local}/{,s}bin(N)
  /usr/local/{,s}bin(N)
  /usr/games
  ${ASDF_DATA_DIR:-$HOME/.asdf}/shims
  $path
)

fpath=(
  $HOME/.zsh/completions
  $fpath
)

# Homebrew / Linuxbrew, if installed. Checked as a file test rather than
# `command -v brew` since brew's own bin dir isn't on $PATH yet at this point.
# Covers: macOS Apple Silicon, macOS Intel, and Linuxbrew (Ubuntu/WSL2).
for __brew_prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
  if [[ -x "${__brew_prefix}/bin/brew" ]]; then
    eval "$(${__brew_prefix}/bin/brew shellenv)"
    fpath=("${__brew_prefix}/share/zsh/site-functions" $fpath)
    break
  fi
done
unset __brew_prefix

# Editor
export VISUAL=vim
#if command -v micro > /dev/null 2>&1; then
#  export VISUAL=micro
#fi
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
