#!/bin/sh
#
# init.fish - Universal Fish Shell Installer
# https://init.fish
#
# Installs Fish shell using your OS's native package manager, creates
# ~/.config/fish/config.fish, and registers Fish in /etc/shells.
#
set -eu

TARGET_MAJOR=4

# --- Output Helpers ---
info() { printf '\033[1;32m[INFO]\033[0m %s\n' "$1"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$1" >&2; }
err()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$1" >&2; exit 1; }

# --- Privilege & Network Helpers ---
resolve_sudo() {
    if [ "${SUDO_RESOLVED:-0}" -eq 1 ]; then
        return 0
    fi

    if [ "$(id -u)" -eq 0 ]; then
        SUDO=""
    elif command -v sudo >/dev/null 2>&1; then
        SUDO="sudo"
    elif command -v doas >/dev/null 2>&1; then
        SUDO="doas"
    elif command -v run0 >/dev/null 2>&1; then
        SUDO="run0"
    else
        err "Root privileges required. Re-run as root or install sudo, doas, or run0."
    fi

    SUDO_RESOLVED=1
}

run_root() {
    resolve_sudo
    if [ -n "$SUDO" ]; then
        printf '+ %s %s\n' "$SUDO" "$*" >&2
        "$SUDO" "$@"
    else
        printf '+ %s\n' "$*" >&2
        "$@"
    fi
}

fetch() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$1"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O - "$1"
    else
        err "Either curl or wget is required to download $1"
    fi
}

prompt_yes_no() {
    if [ -t 0 ]; then
        printf '%s' "$1"
        read -r answer || return 1
    elif [ -r /dev/tty ]; then
        printf '%s' "$1"
        read -r answer < /dev/tty || return 1
    else
        return 1
    fi

    case "$answer" in
        y|Y|yes|YES) return 0 ;;
        *) return 1 ;;
    esac
}

# --- Step 1: Detect OS and Package Manager ---
detect_platform() {
    OS=$(uname -s)
    DISTRO="unknown"
    DISTRO_LIKE=""
    DISTRO_VERSION=""
    DISTRO_UBUNTU_CODENAME=""

    info "Detected OS: $OS ($(uname -m))"

    case "$OS" in
        Darwin)
            if command -v brew >/dev/null 2>&1; then
                PKG_MANAGER="brew"
            elif command -v port >/dev/null 2>&1; then
                PKG_MANAGER="port"
            else
                err "No supported macOS package manager found. Install Homebrew (https://brew.sh) or MacPorts (https://www.macports.org)."
            fi
            ;;
        Linux)
            if [ -r /etc/os-release ]; then
                # shellcheck disable=SC1091
                . /etc/os-release
                DISTRO="${ID:-unknown}"
                DISTRO_LIKE="${ID_LIKE:-}"
                DISTRO_VERSION="${VERSION_ID:-}"
                DISTRO_UBUNTU_CODENAME="${UBUNTU_CODENAME:-}"
            fi

            if command -v apt-get >/dev/null 2>&1; then
                PKG_MANAGER="apt"
            elif command -v dnf >/dev/null 2>&1; then
                PKG_MANAGER="dnf"
            elif command -v yum >/dev/null 2>&1; then
                PKG_MANAGER="yum"
            elif command -v pacman >/dev/null 2>&1; then
                PKG_MANAGER="pacman"
            elif command -v apk >/dev/null 2>&1; then
                PKG_MANAGER="apk"
            elif command -v zypper >/dev/null 2>&1; then
                PKG_MANAGER="zypper"
            else
                err "No supported package manager found (supported: apt, dnf, yum, pacman, apk, zypper)."
            fi
            ;;
        *)
            err "Unsupported operating system: $OS"
            ;;
    esac

    info "Detected package manager: $PKG_MANAGER"
}

# --- Step 2: Configure Official Fish APT Repository (Debian / Ubuntu) ---
setup_debian_apt_repo() {
    debian_major="${DISTRO_VERSION%%.*}"
    case "$debian_major" in
        ""|*[!0-9]*)
            warn "Debian VERSION_ID not detected (testing/sid?); using default apt repository."
            return 0
            ;;
    esac

    repo_base="https://download.opensuse.org/repositories/shells:/fish:/release:/${TARGET_MAJOR}/Debian_${debian_major}"
    key_url="$repo_base/Release.key"
    keyring="/usr/share/keyrings/fish-archive-keyring.gpg"
    list_file="/etc/apt/sources.list.d/fish-shell.list"

    info "Configuring official Fish repository for Debian $debian_major..."
    run_root env DEBIAN_FRONTEND=noninteractive apt-get update
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates gnupg

    key_data=$(fetch "$key_url") || err "Failed to download Fish repository key from $key_url"
    tmp_key=$(mktemp)
    trap 'rm -f "$tmp_key"' EXIT HUP INT TERM

    printf '%s\n' "$key_data" | gpg --dearmor > "$tmp_key" \
        || err "Failed to process Fish repository key from $key_url"

    run_root mkdir -p --mode=0755 /usr/share/keyrings
    run_root install -m 0644 "$tmp_key" "$keyring"
    rm -f "$tmp_key"
    trap - EXIT HUP INT TERM

    printf 'deb [signed-by=%s] %s/ /\n' "$keyring" "$repo_base" | run_root tee "$list_file" >/dev/null
    run_root chmod 0644 "$list_file"
}

setup_ubuntu_apt_repo() {
    info "Configuring official Fish repository for Ubuntu..."
    if ! command -v add-apt-repository >/dev/null 2>&1; then
        run_root env DEBIAN_FRONTEND=noninteractive apt-get update
        run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y software-properties-common
    fi
    run_root env DEBIAN_FRONTEND=noninteractive add-apt-repository -y "ppa:fish-shell/release-${TARGET_MAJOR}" \
        || err "Failed to add Fish Ubuntu PPA (ppa:fish-shell/release-${TARGET_MAJOR})."
}

setup_fish_apt_repo() {
    case "$DISTRO" in
        debian)
            setup_debian_apt_repo
            ;;
        ubuntu)
            setup_ubuntu_apt_repo
            ;;
        *)
            case " $DISTRO_LIKE " in
                *" ubuntu "*)
                    if [ -n "$DISTRO_UBUNTU_CODENAME" ]; then
                        setup_ubuntu_apt_repo
                    fi
                    ;;
            esac
            ;;
    esac
}

# --- Step 3: Install or Upgrade Fish ---
fish_major_version() {
    fish --version 2>/dev/null | sed -n 's/.*version \([0-9][0-9]*\)\..*/\1/p'
}

install_fish() {
    upgrading=0
    if command -v fish >/dev/null 2>&1; then
        current_ver=$(fish --version 2>/dev/null || printf 'unknown')
        current_major=$(fish_major_version)
        if [ -n "$current_major" ] && [ "$current_major" -lt "$TARGET_MAJOR" ]; then
            info "Detected older Fish installation: $current_ver (latest major is ${TARGET_MAJOR}.x)"
            if [ "$NON_INTERACTIVE" -eq 1 ] || prompt_yes_no "Upgrade Fish to ${TARGET_MAJOR}.x in place? (y/N) "; then
                upgrading=1
            else
                info "Keeping existing Fish installation."
                return 0
            fi
        else
            info "Fish is already installed: $current_ver"
            return 0
        fi
    fi

    if [ "$upgrading" -eq 1 ]; then
        info "Upgrading Fish shell in place..."
    else
        info "Installing Fish shell..."
    fi

    case "$PKG_MANAGER" in
        brew)
            if [ "$upgrading" -eq 1 ]; then
                printf '+ brew upgrade fish\n' >&2
                brew upgrade fish
            else
                printf '+ brew install fish\n' >&2
                brew install fish
            fi
            ;;
        port)
            if [ "$upgrading" -eq 1 ]; then
                run_root port upgrade fish
            else
                run_root port install fish
            fi
            ;;
        apt)
            setup_fish_apt_repo
            run_root env DEBIAN_FRONTEND=noninteractive apt-get update
            run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y fish
            ;;
        dnf)
            if [ "$upgrading" -eq 1 ]; then
                run_root dnf upgrade -y fish
            else
                run_root dnf install -y fish
            fi
            ;;
        yum)
            if [ "$upgrading" -eq 1 ]; then
                run_root yum update -y fish
            else
                run_root yum install -y fish
            fi
            ;;
        pacman)
            run_root pacman -S --noconfirm fish
            ;;
        apk)
            run_root apk add --no-cache --upgrade fish
            ;;
        zypper)
            if [ "$upgrading" -eq 1 ]; then
                run_root zypper --non-interactive update fish
            else
                run_root zypper --non-interactive install fish
            fi
            ;;
        *)
            err "Unsupported package manager: $PKG_MANAGER"
            ;;
    esac

    command -v fish >/dev/null 2>&1 || err "Fish installation failed."
    installed_ver=$(fish --version 2>/dev/null || printf 'fish')
    info "Installed: $installed_ver"

    if [ "$upgrading" -eq 1 ]; then
        new_major=$(fish_major_version)
        if [ -n "$new_major" ] && [ "$new_major" -lt "$TARGET_MAJOR" ]; then
            warn "Active fish ($(command -v fish)) is still $installed_ver; another install may precede it in PATH or your distro repo has not packaged ${TARGET_MAJOR}.x yet."
        fi
    fi
}

# --- Step 4: Configure Fish & /etc/shells ---
setup_fish_config() {
    config_dir="$HOME/.config/fish"
    config_file="$config_dir/config.fish"

    if [ ! -d "$config_dir" ]; then
        info "Creating Fish config directory: $config_dir"
        mkdir -p "$config_dir"
    fi

    if [ ! -f "$config_file" ]; then
        info "Creating Fish config file: $config_file"
        : > "$config_file"
    fi
}

add_fish_to_shells() {
    fish_path=$(command -v fish)
    if [ ! -f /etc/shells ]; then
        return 0
    fi

    if grep -Fxq "$fish_path" /etc/shells; then
        info "Fish is already listed in /etc/shells"
    else
        info "Adding $fish_path to /etc/shells"
        printf '%s\n' "$fish_path" | run_root tee -a /etc/shells >/dev/null
    fi
}

offer_change_shell() {
    fish_path=$(command -v fish)

    if [ "$(id -u)" -eq 0 ]; then
        warn "Running as root; skipping default shell change."
        return 0
    fi

    if [ "$(basename "${SHELL:-}")" = "fish" ]; then
        info "Default shell is already Fish."
        return 0
    fi

    if [ "$NON_INTERACTIVE" -eq 1 ] || ! command -v chsh >/dev/null 2>&1; then
        info "To set Fish as your default shell, run: chsh -s $fish_path"
        return 0
    fi

    if prompt_yes_no "Change your default shell to Fish? (y/N) "; then
        if chsh -s "$fish_path"; then
            info "Default shell changed to Fish. Log out and back in for it to take effect."
        else
            warn "Could not change default shell automatically. Run: chsh -s $fish_path"
        fi
    else
        info "Default shell unchanged. To change it later, run: chsh -s $fish_path"
    fi
}

# --- CLI Usage ---
show_help() {
    cat <<'EOF'
Usage: sh install.sh [OPTIONS]

Universal Fish Shell Installer (https://init.fish)

OPTIONS:
    -y, --yes     Non-interactive mode (skips default shell change prompt)
    -h, --help    Show this help message

EXAMPLES:
    curl -fsSL https://init.fish | sh
    curl -fsSL https://init.fish | sh -s -- -y
EOF
}

# --- Main ---
main() {
    NON_INTERACTIVE=0
    for arg in "$@"; do
        case "$arg" in
            -y|--yes)
                NON_INTERACTIVE=1
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                err "Unknown option: $arg (use -h for help)"
                ;;
        esac
    done

    detect_platform
    install_fish
    setup_fish_config
    add_fish_to_shells
    offer_change_shell

    info "Installation complete! Docs: https://fishshell.com/docs/current/"
}

main "$@"
