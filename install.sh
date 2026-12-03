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
)
LINUX_LINKS=(
    .config/terminator/config
)

# Packages installed by the system package manager (not with --user-only)
LINUX_PACKAGES=(zsh git curl tar cowsay fortune-mod figlet)
MACOS_PACKAGES=(cowsay fortune figlet)

info() { printf '\033[0;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[0;31mError:\033[0m %s\n' "$*" >&2; exit 1; }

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

# Run a command as root: directly when we are root, otherwise through sudo.
as_root() {
    if [[ ${EUID} -eq 0 ]]; then
        "$@"
    elif command -v sudo > /dev/null 2>&1; then
        sudo "$@"
    else
        return 1
    fi
}

#
# System packages
#
install_linux_packages() {
    local cmd
    case "${PLATFORM}" in
        arch)   cmd=(pacman -Syu --needed --noconfirm "${LINUX_PACKAGES[@]}") ;;
        fedora) cmd=(dnf install -y "${LINUX_PACKAGES[@]}") ;;
        debian) cmd=(env DEBIAN_FRONTEND=noninteractive apt-get install -y "${LINUX_PACKAGES[@]}" ca-certificates) ;;
        *)
            warn "Unknown Linux distribution, install these packages yourself: ${LINUX_PACKAGES[*]}"
            return 0
            ;;
    esac

    info "Installing system packages: ${LINUX_PACKAGES[*]}"
    if [[ "${PLATFORM}" == debian ]]; then
        as_root apt-get update || true
    fi
    if ! as_root "${cmd[@]}"; then
        warn "Installing system packages failed (see above). Install these yourself: ${LINUX_PACKAGES[*]}"
    fi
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

install_macos_packages() {
    if ! xcode-select -p > /dev/null 2>&1; then
        info "Installing the Xcode command line tools"
        xcode-select --install || true
        die "Finish the Xcode command line tools installation, then run this script again."
    fi

    local brew
    brew="$(find_brew)"
    if [[ -z "${brew}" ]]; then
        info "Installing Homebrew"
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        brew="$(find_brew)"
        [[ -n "${brew}" ]] || die "Homebrew installation failed."
    fi

    info "Installing Homebrew packages: ${MACOS_PACKAGES[*]}"
    "${brew}" install "${MACOS_PACKAGES[@]}"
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
backup() {
    local target="$1" rel="$2"
    mkdir -p "$(dirname "${BACKUP_DIR}/${rel}")"
    mv "${target}" "${BACKUP_DIR}/${rel}"
    info "Backed up ~/${rel} to ${BACKUP_DIR/#${HOME}/\~}/${rel}"
}

link() {
    local rel="$1" src="${DOTFILES_DIR}/$1" dst="${HOME}/$1"

    [[ -e "${src}" ]] || die "Missing file in repository: ${rel}"
    if [[ -L "${dst}" && "$(readlink "${dst}")" == "${src}" ]]; then
        return 0
    fi
    if [[ -e "${dst}" || -L "${dst}" ]]; then
        backup "${dst}" "${rel}"
    fi
    mkdir -p "$(dirname "${dst}")"
    ln -s "${src}" "${dst}"
    info "Linked ~/${rel}"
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
    info "Saved your git name and email to ~/.config/git/config.local"
}

link_files() {
    seed_git_local
    for rel in "${LINKS[@]}"; do
        link "${rel}"
    done
    if [[ "${PLATFORM}" != macos ]]; then
        for rel in "${LINUX_LINKS[@]}"; do
            link "${rel}"
        done
    fi
}

#
# Tools
#
install_mise() {
    local mise="${HOME}/.local/bin/mise"
    if [[ ! -x "${mise}" ]]; then
        info "Installing mise to ~/.local/bin/mise"
        curl -fsSL https://mise.run | MISE_INSTALL_PATH="${mise}" sh
    fi

    info "Installing tools with mise"
    "${mise}" install --yes
}

warm_up_zinit() {
    info "Installing zsh plugins with zinit"
    # Loading .zshrc clones zinit; the burst runs all deferred (turbo) plugin
    # loads right away so everything is downloaded now, not in your first shell.
    # Line-editor plugins complain that there is no terminal; that's expected.
    DOTFILES_NO_WELCOME=1 zsh -ic '@zinit-scheduler burst' < /dev/null > /dev/null \
        2> >(grep -v "can't change option: zle" >&2) \
        || warn "zinit did not finish cleanly; it will retry when you start zsh."
}

change_shell() {
    local zsh_path current
    zsh_path="$(command -v zsh)"
    current="$(basename "${SHELL:-}")"
    [[ "${current}" == zsh ]] && return 0

    if [[ ! -t 0 ]]; then
        info "Not running interactively; leaving your login shell as ${SHELL:-unknown}"
        return 0
    fi

    read -r -p "Make zsh your default shell? [y/N] " answer
    [[ "${answer}" =~ ^[Yy] ]] || return 0

    if ! grep -qx "${zsh_path}" /etc/shells 2> /dev/null; then
        echo "${zsh_path}" | as_root tee -a /etc/shells > /dev/null \
            || { warn "Could not add ${zsh_path} to /etc/shells"; return 0; }
    fi
    chsh -s "${zsh_path}" || warn "chsh failed; run 'chsh -s ${zsh_path}' yourself."
}

#
# Main
#
detect_platform
info "Installing dotfiles from ${DOTFILES_DIR} (${PLATFORM}$([[ ${USER_ONLY} -eq 1 ]] && echo ', user only'))"

if [[ ${USER_ONLY} -eq 0 ]]; then
    case "${PLATFORM}" in
        macos) install_macos_packages ;;
        *)     install_linux_packages ;;
    esac
fi
check_requirements
link_files
install_mise
warm_up_zinit
if [[ ${USER_ONLY} -eq 0 ]]; then
    change_shell
fi

info "Done. Start a new shell (or run: exec zsh)."
