#
# Functions
#
function mktar() {
  tar cvf  "${1%%/}.tar" "${1%%/}/";
}

# Create a tar.gz archive from given directory
function mktgz() {
  tar cvzf "${1%%/}.tar.gz" "${1%%/}/";
}

# Create a tar.bz2 archive from given directory
function mktbz() {
  tar cvjf "${1%%/}.tar.bz2" "${1%%/}/";
}

function upinfo () {
  echo -ne "\t ";uptime | awk /'up/ {print $3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13}'
}

# yazi: cd the shell into wherever you were browsing on quit (official wrapper,
# see https://yazi-rs.github.io/docs/quick-start#shell-wrapper)
y() {
  local tmp cwd
  tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
  command yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  [[ -n "$cwd" && "$cwd" != "$PWD" && -d "$cwd" ]] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}

# Repository these dotfiles are linked from (~/.zsh is a symlink into it)
typeset -g DOTFILES_DIR="${${(%):-%x}:A:h:h}"

# Update everything: the dotfiles themselves, mise and its tools, zinit and
# its plugins, and Homebrew on macOS. Cached init scripts and completions are
# cleared so the next shell regenerates them.
dotfiles-update() {
  print -P "%F{cyan}==> dotfiles%f"
  git -C "$DOTFILES_DIR" pull --ff-only || return 1

  if (( ${+commands[mise]} )); then
    print -P "%F{cyan}==> mise%f"
    mise self-update --yes
    mise upgrade --yes
  fi

  print -P "%F{cyan}==> zinit%f"
  zinit self-update
  zinit update --all --parallel

  if [[ "$SYSTEM" == "Darwin" ]] && (( ${+commands[brew]} )); then
    print -P "%F{cyan}==> brew%f"
    brew upgrade
  fi

  rm -rf "${ZSH_CACHE_DIR}/init" "${ZSH_CACHE_DIR}/completions"
  # Force a full compinit rescan, since zsh-completions etc. may have changed
  rm -f "${ZDOTDIR:-$HOME}"/.zcompdump{,.zwc}
  print -P "%F{green}Done. Run ${DOTFILES_DIR}/install.sh if new files were added, then restart your shell.%f"
}

# Make `git push -f` / `--force` a safe force push: refuse to overwrite remote
# commits you haven't fetched. Use `command git push --force` to really force.
git() {
  if [[ "$1" == push ]]; then
    local -a args=(push)
    local arg
    for arg in "${@:2}"; do
      case "$arg" in
        -f|--force) args+=(--force-with-lease --force-if-includes) ;;
        *) args+=("$arg") ;;
      esac
    done
    command git "${args[@]}"
  else
    command git "$@"
  fi
}
