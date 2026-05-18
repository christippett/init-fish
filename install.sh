#!/bin/bash
#
# init.fish - Universal Fish Shell Installer
# https://init.fish
#
# Installs Fish shell and essential tooling across different platforms
#
set -euo pipefail

# Global flags
NON_INTERACTIVE=0

# --- Helper Functions ---
err() { echo -e "\033[1;31m[ERROR]\033[0m $1" >&2; exit 1; }
info() { echo -e "\033[1;32m[INFO]\033[0m $1"; }
warn() { echo -e "\033[1;33m[WARN]\033[0m $1"; }
log() {
    printf "%*s" "$1"
    printf '\e[1;34m%s\e[0m\n' "$2";
}

read_user_input() {
    local var_name="$1"
    local prompt="${2:-}"
    local value=""

    if [[ -t 0 ]]; then
        if [[ -n "$prompt" ]]; then
            read -r -p "$prompt" value || return 1
        else
            read -r value || return 1
        fi
        printf -v "$var_name" '%s' "$value"
        return 0
    fi

    # If input is piped into the script, consume that first.
    if read -r value; then
        printf -v "$var_name" '%s' "$value"
        return 0
    fi

    # When running via "curl ... | bash", stdin is exhausted script content.
    # Fall back to the controlling terminal for interactive prompts.
    if [[ -r /dev/tty ]]; then
        if [[ -n "$prompt" ]]; then
            read -r -p "$prompt" value < /dev/tty || return 1
        else
            read -r value < /dev/tty || return 1
        fi
        printf -v "$var_name" '%s' "$value"
        return 0
    fi

    return 1
}

DIVIDER="〜 〜 〜 〜 〜 〜 〜 〜 〜 〜 〜 〜 〜 〜 〜 〜 〜"

# --- Pre-flight Checks ---
run_preflight_checks() {
    # --- Root Check ---
    # if [[ $EUID -ne 0 ]]; then
    #   err "This script must be run as root. Please use sudo or switch to the root user."
    # fi

    # --- Command Check ---
    REQUIRED_CMDS=(unzip mktemp grep sort find)
    DOWNLOAD_CMDS=(wget curl)
    MISSING_CMDS=()

    for cmd in "${REQUIRED_CMDS[@]}"; do
      command -v "$cmd" >/dev/null 2>&1 || MISSING_CMDS+=("$cmd")
    done
    for cmd in "${DOWNLOAD_CMDS[@]}"; do
      if command -v "$cmd" >/dev/null 2>&1; then DOWNLOAD_CMD="$cmd"; break; fi
    done
    [[ ${#MISSING_CMDS[@]} -ne 0 ]] && err "Missing commands: ${MISSING_CMDS[*]}"
    [[ -z "$DOWNLOAD_CMD" ]] && err "No download command found (wget/curl)"
    info "All required commands are present."
}

# --- Detect OS and Package Manager ---
detect_os() {
    OS=$(uname -s)
    ARCH=$(uname -m)

    info "Detected OS: $OS ($ARCH)"

    case "$OS" in
        Darwin)
            OS_TYPE="macos"
            if command -v brew >/dev/null 2>&1; then
                PKG_MANAGER="brew"
            elif command -v port >/dev/null 2>&1; then
                PKG_MANAGER="port"
            else
                err "No supported macOS package manager found. Install Homebrew (https://brew.sh) or MacPorts (https://www.macports.org/install.php)"
            fi
            info "Detected package manager: $PKG_MANAGER"
            ;;
        Linux)
            OS_TYPE="linux"
            if [ -f /etc/os-release ]; then
                . /etc/os-release
                DISTRO=$ID
            else
                DISTRO="unknown"
            fi

            # Detect package manager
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
                err "No supported package manager found. Supported: apt, dnf, yum, pacman, apk, zypper"
            fi
            info "Detected package manager: $PKG_MANAGER"
            ;;
        *)
            err "Unsupported operating system: $OS"
            ;;
    esac
}

# --- Configure Official Fish APT Sources ---
setup_official_fish_apt_repo() {
    if [ "$PKG_MANAGER" != "apt" ]; then
        return 0
    fi

    case "${DISTRO:-}" in
        debian)
            setup_debian_fish_apt_repo
            ;;
        ubuntu)
            setup_ubuntu_fish_apt_repo
            ;;
    esac
}

setup_debian_fish_apt_repo() {
    local debian_version="${VERSION_ID:-}"
    local repo_base
    local key_url
    local keyring="/usr/share/keyrings/fish-archive-keyring.gpg"
    local list_file="/etc/apt/sources.list.d/fish-shell.list"
    local tmp_key

    debian_version="${debian_version%%.*}"
    [ -z "$debian_version" ] && err "Unable to detect Debian VERSION_ID for Fish repository setup"

    repo_base="https://download.opensuse.org/repositories/shells:/fish/Debian_${debian_version}"
    key_url="$repo_base/Release.key"

    info "Configuring official Fish repository for Debian..."
    sudo apt-get update
    sudo apt-get install -y ca-certificates gnupg

    tmp_key=$(mktemp)
    if [ "$DOWNLOAD_CMD" = "curl" ]; then
        curl -fsSL "$key_url" -o "$tmp_key" || {
            rm -f "$tmp_key"
            err "Failed to download Fish repository key from $key_url"
        }
    else
        wget -q "$key_url" -O "$tmp_key" || {
            rm -f "$tmp_key"
            err "Failed to download Fish repository key from $key_url"
        }
    fi

    gpg --dearmor < "$tmp_key" | sudo tee "$keyring" >/dev/null || {
        rm -f "$tmp_key"
        err "Failed to install Fish repository keyring at $keyring"
    }
    rm -f "$tmp_key"

    echo "deb [signed-by=$keyring] $repo_base/ /" | sudo tee "$list_file" >/dev/null || {
        err "Failed to write Fish repository source file: $list_file"
    }

    info "Configured official Fish Debian repository"
}

setup_ubuntu_fish_apt_repo() {
    info "Configuring official Fish repository for Ubuntu..."

    if ! command -v add-apt-repository >/dev/null 2>&1; then
        sudo apt-get update
        sudo apt-get install -y software-properties-common
    fi

    sudo add-apt-repository -y ppa:fish-shell/release-4 || {
        err "Failed to add Fish Ubuntu repository: ppa:fish-shell/release-4"
    }

    info "Configured official Fish Ubuntu repository"
}

# --- Check if Fish is Already Installed ---
check_fish_installed() {
    if command -v fish >/dev/null 2>&1; then
        FISH_VERSION=$(fish --version 2>/dev/null | awk '{print $3}')
        info "Detected existing Fish installation: $FISH_VERSION"
        return 0
    else
        return 1
    fi
}

# --- Install Fish Shell ---
install_fish() {
    info "Installing Fish shell..."

    case "$PKG_MANAGER" in
        brew)
            brew install fish
            ;;
        port)
            sudo port install fish
            ;;
        apt)
            setup_official_fish_apt_repo
            sudo apt-get update
            sudo apt-get install -y fish
            ;;
        dnf)
            sudo dnf install -y fish
            ;;
        yum)
            sudo yum install -y fish
            ;;
        pacman)
            sudo pacman -S --noconfirm fish
            ;;
        apk)
            sudo apk add --no-cache fish
            ;;
        zypper)
            sudo zypper install -y fish
            ;;
        *)
            err "Package manager $PKG_MANAGER not supported"
            ;;
    esac

    if command -v fish >/dev/null 2>&1; then
        FISH_VERSION=$(fish --version 2>/dev/null | awk '{print $3}')
        info "Fish shell installed successfully: $FISH_VERSION"
    else
        err "Fish installation failed"
    fi
}

# --- Create Fish Config Directory ---
setup_fish_config() {
    FISH_CONFIG_DIR="$HOME/.config/fish"
    FISH_CONFIG_FILE="$FISH_CONFIG_DIR/config.fish"

    if [ -d "$FISH_CONFIG_DIR" ] && [ -f "$FISH_CONFIG_FILE" ]; then
        info "Existing Fish config found"
        return
    fi

    if [ ! -d "$FISH_CONFIG_DIR" ]; then
        info "Creating Fish config directory: $FISH_CONFIG_DIR"
        mkdir -p "$FISH_CONFIG_DIR"
    fi

    if [ ! -f "$FISH_CONFIG_FILE" ]; then
        info "Creating Fish config file: $FISH_CONFIG_FILE"
        touch "$FISH_CONFIG_FILE"
    fi
}

# --- Source Extras Installer ---
source_extras_script() {
    # Try to find extras.sh in the same directory as this script
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    EXTRAS_SCRIPT="$SCRIPT_DIR/extras.sh"

    # Export PKG_MANAGER so extras.sh can use it
    export PKG_MANAGER

    if [ -f "$EXTRAS_SCRIPT" ]; then
        source "$EXTRAS_SCRIPT"
        return 0
    else
        # Try to download from same source if running from URL
        if [ -n "${INIT_FISH_SOURCE:-}" ]; then
            info "Downloading extras installer..."
            local EXTRAS_URL="${INIT_FISH_SOURCE%/*}/extras.sh"
            EXTRAS_SCRIPT="/tmp/init-fish-extras-$$.sh"

            if command -v curl >/dev/null 2>&1; then
                curl -fsSL "$EXTRAS_URL" -o "$EXTRAS_SCRIPT" 2>/dev/null || {
                    warn "Could not download extras installer"
                    return 1
                }
            elif command -v wget >/dev/null 2>&1; then
                wget -q "$EXTRAS_URL" -O "$EXTRAS_SCRIPT" 2>/dev/null || {
                    warn "Could not download extras installer"
                    return 1
                }
            else
                warn "Could not download extras installer (no curl or wget)"
                return 1
            fi

            source "$EXTRAS_SCRIPT"
            rm -f "$EXTRAS_SCRIPT"
            return 0
        else
            warn "Extras installer not found, skipping optional components"
            return 1
        fi
    fi
}

# --- Add Fish to /etc/shells ---
add_fish_to_shells() {
    FISH_PATH=$(command -v fish)

    if [ -f /etc/shells ]; then
        if grep -q "$FISH_PATH" /etc/shells; then
            info "Fish already listed in /etc/shells"
        else
            info "Adding Fish to /etc/shells (may require sudo)"
            echo "$FISH_PATH" | sudo tee -a /etc/shells >/dev/null
        fi
    fi
}

# --- Offer to Change Default Shell ---
offer_change_shell() {
    FISH_PATH=$(command -v fish)
    CURRENT_SHELL=$(basename "$SHELL")

    if [[ $EUID -eq 0 ]]; then
      warn "Skipping changing shell when running as root."
      return
    fi

    if [ "$CURRENT_SHELL" = "fish" ]; then
        info "The current user's shell is already set to Fish"
        return
    else
        if [ "${NON_INTERACTIVE:-0}" -eq 1 ]; then
            info "Non-interactive mode: Skipping shell change prompt"
            info "To change your default shell later, run: chsh -s $FISH_PATH"
        else
            if ! read_user_input answer "Do you want to change your default shell to Fish? (y/N) "; then
                warn "Unable to read interactive input. Default shell not changed."
                answer="n"
            fi
            if [[ "$answer" =~ ^[Yy]$ ]]; then
                chsh -s "$FISH_PATH"
                info "Default shell changed to Fish. Please log out and log back in for the change to take effect."
            else
                info "Default shell not changed. You can change it later by running: chsh -s $FISH_PATH"
            fi
        fi
    fi
}

# --- Help Function ---
show_help() {
    cat << EOF
Usage: bash install.sh [OPTIONS]

Universal Fish Shell Installer

OPTIONS:
    -y, --yes           Non-interactive mode. Automatically installs Fish shell
                        without prompts. Skips shell change prompt.
    -h, --help          Show this help message

INTERACTIVE MODE (default):
    Without flags, the script will show a menu with options:
    1. Install Fish - Install and configure Fish shell
    2. Install plugins + extras - Install Fisher, Tide, fzf (interactive only)

EXAMPLES:
    # Interactive installation
    bash install.sh

    # Non-interactive installation (for CI/CD, Docker, automation)
    bash install.sh -y

    # Remote non-interactive installation
    curl -fsSL https://init.fish | bash -s -- -y

For more information, visit: https://init.fish
EOF
}

# --- Main Installation Flow ---
main() {
    # Parse command-line arguments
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
                err "Unknown option: $arg. Use -h for help."
                ;;
        esac
    done

    echo ""
    log 1 "🌊 init.fish"
    echo ""

    if [ "$NON_INTERACTIVE" -eq 1 ]; then
        info "Running in non-interactive mode (-y flag)"
        choice="1"
    else
        echo "Please choose an option:"
        echo "1. Install Fish shell"
        echo "2. Install plugins"
        if ! read_user_input choice "Enter your choice [1-2]: "; then
            err "Unable to read interactive input. Re-run with '-y' for non-interactive mode."
        fi
        echo ""
    fi

    run_preflight_checks
    detect_os

    case "$choice" in
        1)
            # Check if Fish is already installed
            if check_fish_installed; then
                info "Skipping Fish installation"
            else
                install_fish
            fi

            setup_fish_config # Setup Fish config
            add_fish_to_shells # Add Fish to /etc/shells
            offer_change_shell

            echo ""
            log 0 "$DIVIDER"
            echo ""
            log 1 "Installation complete!"
            log 3 "⁃ Documentation: https://fishshell.com/docs/current/"
            echo ""
            log 1 "Happy Fishing! 🎣"
            echo ""
            log 0 "$DIVIDER"
            echo ""
            ;;
        2)
            if source_extras_script; then
                # extras.sh was sourced, run the interactive installer
                install_extras || true  # Don't fail if user skips extras
            fi
            ;;
        *)
            err "Invalid choice. Please run the script again and select a number between 1 and 2."
            ;;
    esac
}

main "$@"
