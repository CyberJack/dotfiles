#!/usr/bin/env zsh
# vim:syntax=zsh
# vim:filetype=zsh

# https://blog.patshead.com/2011/04/improve-your-oh-my-zsh-startup-time-maybe.html
skip_global_compinit=1

# Don't let macOS Terminal.app keep per-window history in ~/.zsh_sessions,
# next to the shared history in ~/.zsh_history
export SHELL_SESSIONS_DISABLE=1

# Derived from zsh's built-in $OSTYPE instead of forking uname(1) for every
# zsh process (scripts included).
case $OSTYPE in
  darwin*) export SYSTEM=Darwin ;;
  linux*)  export SYSTEM=Linux ;;
  *)       export SYSTEM=$(uname -s) ;;
esac

# https://github.com/sorin-ionescu/prezto/blob/master/runcoms/zshenv
# Ensure that a non-login, non-interactive shell has a defined environment.
if [[ ( "$SHLVL" -eq 1 && ! -o LOGIN ) && -s "${ZDOTDIR:-$HOME}/.zprofile" ]]; then
  source "${ZDOTDIR:-$HOME}/.zprofile"
fi
