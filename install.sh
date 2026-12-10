#!/usr/bin/env bash
#
# Install these dotfiles on macOS or Linux (Arch, Debian/Ubuntu, Fedora).
# Safe to run again: existing links are left alone, everything else that is
# in the way is moved to ~/.dotfiles-backup/<timestamp>/.
#
#   ./install.sh               install packages, link files, set up tools
#   ./install.sh --user-only   only touch your home directory (no sudo,
#                              no package manager, no Homebrew, no chsh)
#
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="${HOME}/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
LOG="${XDG_CACHE_HOME:-${HOME}/.cache}/dotfiles/install.log"
USER_ONLY=0

# Files and directories linked into $HOME
LINKS=(
    .zshenv
    .zprofile
    .zshrc
    .zlogin
    .zsh
    .vimrc
    .screenrc
    .config/git/config
    .config/git/ignore
    .config/mise/config.toml
    .config/fastfetch/config.jsonc
)
LINUX_LINKS=(
    .config/terminator/config
)

# Packages installed by the system package manager (not with --user-only)
LINUX_PACKAGES=(zsh git curl tar)
MACOS_PACKAGES=()

#
# Output
#
# Every step prints a single status line; the output of the commands it runs
# goes to $LOG and is only shown (the last lines of it) when the step fails.
#
if [[ -t 1 ]]; then
    TTY=1
    BOLD=$'\033[1m' DIM=$'\033[2m' RED=$'\033[31m' GREEN=$'\033[32m' YELLOW=$'\033[33m' RESET=$'\033[0m'
else
    TTY=0
    BOLD='' DIM='' RED='' GREEN='' YELLOW='' RESET=''
fi
STEP_PID=""

ok()   { printf '  %s✓%s %s\n' "${GREEN}" "${RESET}" "$*"; }
note() { printf '    %s%s%s\n' "${DIM}" "$*" "${RESET}"; }
warn() { printf '  %s!%s %s\n' "${YELLOW}" "${RESET}" "$*" >&2; }
die()  { printf '\n%sError:%s %s\n' "${RED}" "${RESET}" "$*" >&2; exit 1; }

on_exit() {
    local status=$?
    [[ -n "${STEP_PID}" ]] && kill "${STEP_PID}" 2> /dev/null
    [[ ${TTY} -eq 1 ]] && printf '\033[?25h'
    if [[ ${status} -ne 0 && -s "${LOG}" ]]; then
        printf '%sFull log: %s%s\n' "${DIM}" "${LOG/#${HOME}/\~}" "${RESET}" >&2
    fi
}
trap on_exit EXIT

# step <title> <command...>
# Runs the command (a function is fine) with its output in the log, showing a
# spinner on a terminal. Returns the command's exit status.
step() {
    local title="$1" status=0
    shift
    printf '\n### %s\n' "${title}" >> "${LOG}"
    local start
    start=$(wc -l < "${LOG}")

    if [[ ${TTY} -eq 1 ]]; then
        local frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏) frame=0
        "$@" >> "${LOG}" 2>&1 < /dev/null &
        STEP_PID=$!
        printf '\033[?25l'
        while kill -0 "${STEP_PID}" 2> /dev/null; do
            printf '\r  %s %s' "${frames[frame++ % ${#frames[@]}]}" "${title}"
            sleep 0.1
        done
        wait "${STEP_PID}" || status=$?
        STEP_PID=""
        printf '\r\033[K\033[?25h'
    else
        "$@" >> "${LOG}" 2>&1 < /dev/null || status=$?
    fi

    if [[ ${status} -eq 0 ]]; then
        ok "${title}"
    else
        printf '  %s✗%s %s\n' "${RED}" "${RESET}" "${title}"
        tail -n "+$((start + 1))" "${LOG}" | tail -n 15 | sed "s/^/    ${DIM}│${RESET} /"
    fi
    return "${status}"
}

usage() {
    sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user-only) USER_ONLY=1 ;;
        -h|--help)   usage; exit 0 ;;
        *)           usage >&2; die "Unknown option: $1" ;;
    esac
    shift
done

#
# Platform detection
#
detect_platform() {
    case "$(uname -s)" in
        Darwin) PLATFORM=macos ;;
        Linux)
            PLATFORM=linux-unknown
            local release ids=""
            for release in /etc/os-release /usr/lib/os-release; do
                if [[ -r "${release}" ]]; then
                    # shellcheck disable=SC1090
                    ids="$(. "${release}"; echo "${ID:-} ${ID_LIKE:-}")"
                    break
                fi
            done
            case " ${ids} " in
                *" arch "*)                PLATFORM=arch ;;
                *" fedora "*)              PLATFORM=fedora ;;
                *" debian "*|*" ubuntu "*) PLATFORM=debian ;;
                *)
                    # No (recognised) os-release, as in some container images:
                    # go by the package manager that is available.
                    if command -v pacman > /dev/null 2>&1; then
                        PLATFORM=arch
                    elif command -v dnf > /dev/null 2>&1; then
                        PLATFORM=fedora
                    elif command -v apt-get > /dev/null 2>&1; then
                        PLATFORM=debian
                    fi
                    ;;
            esac
            ;;
        *) die "Unsupported operating system: $(uname -s)" ;;
    esac
}

platform_name() {
    case "${PLATFORM}" in
        macos)  echo "macOS" ;;
        arch)   echo "Arch Linux" ;;
        fedora) echo "Fedora" ;;
        debian) echo "Debian/Ubuntu" ;;
        *)      echo "Linux (unknown distribution)" ;;
    esac
}

#
# Root access
#
# Steps run in the background, where sudo can't ask for a password. So ask for
# it once up front (sudo -v) and use the cached credentials (sudo -n) later.
#
have_root_access() {
    [[ ${EUID} -eq 0 ]] && return 0
    command -v sudo > /dev/null 2>&1 || return 1
    sudo -n true 2> /dev/null && return 0
    [[ -t 0 ]] || return 1
    note "Administrator access is needed to install packages."
    sudo -v
}

as_root() {
    if [[ ${EUID} -eq 0 ]]; then
        "$@"
    else
        sudo -n "$@"
    fi
}

#
# System packages
#
linux_package_install() {
    case "${PLATFORM}" in
        arch)
            as_root pacman -Sy --needed --noconfirm "${LINUX_PACKAGES[@]}"
            ;;
        fedora)
            as_root dnf install -y "${LINUX_PACKAGES[@]}"
            ;;
        debian)
            as_root apt-get update
            as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "${LINUX_PACKAGES[@]}" ca-certificates
            ;;
    esac
}

install_linux_packages() {
    if [[ "${PLATFORM}" == linux-unknown ]]; then
        warn "Unknown Linux distribution, install these yourself: ${LINUX_PACKAGES[*]}"
        return 0
    fi
    if ! have_root_access; then
        warn "No root or sudo access, install these yourself: ${LINUX_PACKAGES[*]}"
        return 0
    fi

    step "System packages: ${LINUX_PACKAGES[*]}" linux_package_install \
        || warn "Install these yourself: ${LINUX_PACKAGES[*]}"
}

find_brew() {
    local prefix
    for prefix in /opt/homebrew /usr/local; do
        if [[ -x "${prefix}/bin/brew" ]]; then
            echo "${prefix}/bin/brew"
            return 0
        fi
    done
}

install_homebrew() {
    local script
    script="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    NONINTERACTIVE=1 /bin/bash -c "${script}"
}

install_macos_packages() {
    if ! xcode-select -p > /dev/null 2>&1; then
        xcode-select --install > /dev/null 2>&1 || true
        die "Install the Xcode command line tools from the dialog that just opened, then run this script again."
    fi

    local brew
    brew="$(find_brew)"
    if [[ -z "${brew}" ]]; then
        have_root_access || die "Installing Homebrew needs administrator access."
        step "Homebrew" install_homebrew || die "Homebrew installation failed."
        brew="$(find_brew)"
        [[ -n "${brew}" ]] || die "Homebrew installation failed."
    fi

    [[ ${#MACOS_PACKAGES[@]} -gt 0 ]] || return 0
    step "Homebrew packages: ${MACOS_PACKAGES[*]}" "${brew}" install --quiet "${MACOS_PACKAGES[@]}" \
        || warn "Install these yourself: brew install ${MACOS_PACKAGES[*]}"
}

check_requirements() {
    local missing=()
    for cmd in zsh git curl tar; do
        command -v "${cmd}" > /dev/null 2>&1 || missing+=("${cmd}")
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        die "Missing required commands: ${missing[*]}. Install them (or ask your administrator) and run this script again."
    fi
}

#
# Linking
#
LINKED=0
BACKED_UP=()

link() {
    local rel="$1" src="${DOTFILES_DIR}/$1" dst="${HOME}/$1"

    [[ -e "${src}" ]] || die "Missing file in repository: ${rel}"
    if [[ -L "${dst}" && "$(readlink "${dst}")" == "${src}" ]]; then
        return 0
    fi
    if [[ -e "${dst}" || -L "${dst}" ]]; then
        mkdir -p "$(dirname "${BACKUP_DIR}/${rel}")"
        mv "${dst}" "${BACKUP_DIR}/${rel}"
        BACKED_UP+=("${rel}")
    fi
    mkdir -p "$(dirname "${dst}")"
    ln -s "${src}" "${dst}"
    LINKED=$((LINKED + 1))
}

# Keep the git identity of an existing (unlinked) git config by moving it to
# config.local before the file is replaced by a link.
seed_git_local() {
    local current="${HOME}/.config/git/config" local_file="${HOME}/.config/git/config.local"
    [[ -f "${current}" && ! -L "${current}" && ! -e "${local_file}" ]] || return 0

    local name email
    name="$(git config -f "${current}" --get user.name || true)"
    email="$(git config -f "${current}" --get user.email || true)"
    [[ -n "${name}${email}" ]] || return 0

    if [[ -n "${name}" ]]; then git config -f "${local_file}" user.name "${name}"; fi
    if [[ -n "${email}" ]]; then git config -f "${local_file}" user.email "${email}"; fi
    GIT_SEEDED=1
}

link_files() {
    local links=("${LINKS[@]}")
    [[ "${PLATFORM}" != macos ]] && links+=("${LINUX_LINKS[@]}")

    GIT_SEEDED=0
    seed_git_local
    for rel in "${links[@]}"; do
        link "${rel}"
    done

    if [[ ${LINKED} -eq 0 ]]; then
        ok "Dotfiles already linked"
    else
        ok "Linked ${LINKED} of ${#links[@]} dotfiles"
    fi
    if [[ ${#BACKED_UP[@]} -gt 0 ]]; then
        note "Moved existing files to ${BACKUP_DIR/#${HOME}/\~}/:"
        for rel in "${BACKED_UP[@]}"; do
            note "  ${rel}"
        done
    fi
    if [[ ${GIT_SEEDED} -eq 1 ]]; then
        note "Kept your git name and email in ~/.config/git/config.local"
    fi
}

#
# Tools
#
MISE="${HOME}/.local/bin/mise"

install_mise_binary() {
    curl -fsSL https://mise.run | MISE_INSTALL_PATH="${MISE}" sh
}

install_tools() {
    if [[ ! -x "${MISE}" ]]; then
        step "mise" install_mise_binary || die "Could not install mise."
    fi

    local count
    count="$(grep -cE '^[a-z0-9-]+ *=' "${DOTFILES_DIR}/.config/mise/config.toml" || true)"
    step "Tools (${count}) with mise" "${MISE}" install --yes \
        || warn "Not all tools were installed; run 'mise install' to retry."
}

warm_up_zinit() {
    # Loading .zshrc clones zinit; the burst runs all deferred (turbo) plugin
    # loads right away so everything is downloaded now, not in your first shell.
    # A zinit bug aborts .zshrc after it installs a new plugin's completions
    # without a terminal: it prints cmake's completion name -value-,... without
    # `--`, so print parses it as options. One shell therefore only gets a few
    # plugins. Repeat until a shell adds nothing.
    local dir="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit" before after i
    for i in {1..20}; do
        before="$(ls "${dir}/plugins" "${dir}/snippets" 2>/dev/null || true)"
        DOTFILES_NO_WELCOME=1 zsh -ic '@zinit-scheduler burst' || return 1
        after="$(ls "${dir}/plugins" "${dir}/snippets" 2>/dev/null || true)"
        [[ "${before}" == "${after}" ]] && return 0
    done
    return 1
}

change_shell() {
    local zsh_path answer
    zsh_path="$(command -v zsh)"
    [[ "$(basename "${SHELL:-}")" == zsh ]] && return 0
    [[ -t 0 ]] || return 0

    printf '\n'
    read -r -p "  Make zsh your default shell? [y/N] " answer
    [[ "${answer}" =~ ^[Yy] ]] || return 0

    if ! grep -qx "${zsh_path}" /etc/shells 2> /dev/null; then
        if ! have_root_access || ! echo "${zsh_path}" | as_root tee -a /etc/shells > /dev/null; then
            warn "Could not add ${zsh_path} to /etc/shells"
            return 0
        fi
    fi
    if chsh -s "${zsh_path}"; then
        ok "zsh is now your default shell"
    else
        warn "chsh failed; run 'chsh -s ${zsh_path}' yourself."
    fi
}

#
# Main
#
mkdir -p "$(dirname "${LOG}")"
: > "${LOG}"

detect_platform
printf '\n%sDotfiles%s for %s%s\n' "${BOLD}" "${RESET}" "$(platform_name)" \
    "$([[ ${USER_ONLY} -eq 1 ]] && echo ' (user only)')"
note "${DOTFILES_DIR}"
printf '\n'

if [[ ${USER_ONLY} -eq 0 ]]; then
    case "${PLATFORM}" in
        macos) install_macos_packages ;;
        *)     install_linux_packages ;;
    esac
fi
check_requirements
link_files
install_tools
step "zsh plugins with zinit" warm_up_zinit \
    || warn "zinit did not finish; it will retry when you start zsh."
if [[ ${USER_ONLY} -eq 0 ]]; then
    change_shell
fi

printf '\n%sDone!%s Open a new terminal tab to start using it.\n' "${BOLD}" "${RESET}"
note "Log: ${LOG/#${HOME}/\~}"
