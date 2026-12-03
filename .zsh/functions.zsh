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

#
# Allow Midnight Commander to quit into last used directory
#
if [[ -d "/opt/homebrew/Cellar" ]]; then
    . /opt/homebrew/Cellar/midnight-commander/**/libexec/mc/mc.sh
elif [[ -d "/usr/local/Cellar/midnight-commander" ]]; then
    . /usr/local/Cellar/midnight-commander/**/libexec/mc/mc.sh
elif [[ -f "/usr/local/mc/share/mc/bin/mc.sh" ]]; then
    . /usr/local/mc/share/mc/bin/mc.sh
elif [[ -f "/usr/local/share/mc/bin/mc.sh" ]]; then
    . /usr/local/share/mc/bin/mc.sh
elif [[ -f "/usr/share/mc/bin/mc.sh" ]]; then
    . /usr/share/mc/bin/mc.sh
elif [[ -f "/usr/lib/mc/mc.sh" ]]; then
    . /usr/lib/mc/mc.sh
fi
