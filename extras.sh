#!/bin/bash
#
# extras.sh - Fish Shell Extras Installer
# Handles installation of optional Fish shell enhancements
#
# This script is sourced by install.sh after Fish is installed
#

# --- Helper Functions (if not already defined) ---
if ! type err >/dev/null 2>&1; then
    err() { echo -e "\033[1;31m[ERROR]\033[0m $1" >&2; exit 1; }
fi
if ! type info >/dev/null 2>&1; then
    info() { echo -e "\033[1;32m[INFO]\033[0m $1"; }
fi
if ! type warn >/dev/null 2>&1; then
    warn() { echo -e "\033[1;33m[WARN]\033[0m $1"; }
fi
if ! type read_user_input >/dev/null 2>&1; then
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

        if read -r value; then
            printf -v "$var_name" '%s' "$value"
            return 0
        fi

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
fi

# --- Extras Configuration ---
# Default selections (1=selected, 0=not selected)
INSTALL_FISHER=1
INSTALL_TIDE=1
INSTALL_FZF=1

# --- Interactive Selection Menu ---
show_extras_menu() {
    clear
    echo ""
    echo "=========================================="
    echo "  Fish Shell - Optional Extras"
    echo "=========================================="
    echo ""
    echo "Select the extras you want to install:"
    echo ""
    echo "  [$([ $INSTALL_FISHER -eq 1 ] && echo "✓" || echo " ")] 1. Fisher Package Manager"
    echo "      Plugin manager for Fish shell"
    echo ""
    echo "  [$([ $INSTALL_TIDE -eq 1 ] && echo "✓" || echo " ")] 2. Tide Prompt"
    echo "      Beautiful, fast, and customizable prompt"
    echo "      (Requires Fisher)"
    echo ""
    echo "  [$([ $INSTALL_FZF -eq 1 ] && echo "✓" || echo " ")] 3. fzf Integration"
    echo "      Fuzzy finder for commands, history, files"
    echo "      (Requires Fisher)"
    echo ""
    echo "=========================================="
    echo ""
    echo "Commands:"
    echo "  1-3: Toggle selection"
    echo "  a: Select all"
    echo "  n: Select none"
    echo "  c: Continue with installation"
    echo "  q: Quit without installing extras"
    echo ""
    echo -n "Your choice: "
}

# --- Handle User Input ---
handle_menu_choice() {
    local choice="$1"
    
    case "$choice" in
        1)
            [ $INSTALL_FISHER -eq 1 ] && INSTALL_FISHER=0 || INSTALL_FISHER=1
            return 0
            ;;
        2)
            [ $INSTALL_TIDE -eq 1 ] && INSTALL_TIDE=0 || INSTALL_TIDE=1
            return 0
            ;;
        3)
            [ $INSTALL_FZF -eq 1 ] && INSTALL_FZF=0 || INSTALL_FZF=1
            return 0
            ;;
        a|A)
            INSTALL_FISHER=1
            INSTALL_TIDE=1
            INSTALL_FZF=1
            return 0
            ;;
        n|N)
            INSTALL_FISHER=0
            INSTALL_TIDE=0
            INSTALL_FZF=0
            return 0
            ;;
        c|C)
            return 1  # Signal to continue
            ;;
        q|Q)
            return 2  # Signal to quit
            ;;
        *)
            return 0  # Invalid choice, stay in menu
            ;;
    esac
}

# --- Main Menu Loop ---
run_extras_menu() {
    while true; do
        show_extras_menu
        if ! read_user_input choice; then
            warn "Unable to read interactive input. Skipping extras installation."
            return 1
        fi
        
        handle_menu_choice "$choice"
        local result=$?
        
        if [ $result -eq 1 ]; then
            # Continue with installation
            break
        elif [ $result -eq 2 ]; then
            # Quit
            echo ""
            info "Skipping extras installation"
            return 1
        fi
    done
    
    return 0
}

# --- Install Fisher Package Manager ---
install_fisher_extra() {
    if [ $INSTALL_FISHER -eq 0 ]; then
        return 0
    fi
    
    info "Installing Fisher package manager..."
    
    # Check if Fisher is already installed
    if fish -c "type -q fisher" >/dev/null 2>&1; then
        info "Fisher is already installed"
        return 0
    fi
    
    # Install Fisher
    fish -c "curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher" 2>/dev/null || {
        warn "Fisher installation failed"
        return 1
    }
    
    info "Fisher installed successfully"
    return 0
}

# --- Install Tide Prompt ---
install_tide_extra() {
    if [ $INSTALL_TIDE -eq 0 ]; then
        return 0
    fi
    
    # Check if Fisher is needed and available
    if [ $INSTALL_FISHER -eq 0 ]; then
        warn "Tide requires Fisher, but Fisher is not selected. Skipping Tide."
        return 1
    fi
    
    if ! fish -c "type -q fisher" >/dev/null 2>&1; then
        warn "Fisher not found. Cannot install Tide."
        return 1
    fi
    
    info "Installing Tide prompt..."
    
    # Check if Tide is already installed
    if fish -c "type -q tide" >/dev/null 2>&1; then
        info "Tide is already installed"
        return 0
    fi
    
    # Install Tide
    fish -c "fisher install IlanCosman/tide" 2>/dev/null || {
        warn "Tide installation failed"
        return 1
    }
    
    info "Tide installed successfully"
    return 0
}

# --- Install fzf Integration ---
install_fzf_extra() {
    if [ $INSTALL_FZF -eq 0 ]; then
        return 0
    fi
    
    # Check if Fisher is needed and available
    if [ $INSTALL_FISHER -eq 0 ]; then
        warn "fzf integration requires Fisher, but Fisher is not selected. Skipping fzf."
        return 1
    fi
    
    if ! fish -c "type -q fisher" >/dev/null 2>&1; then
        warn "Fisher not found. Cannot install fzf integration."
        return 1
    fi
    
    info "Installing fzf integration..."
    
    # First check if fzf binary is available
    if ! command -v fzf >/dev/null 2>&1; then
        info "Installing fzf binary..."
        
        # Detect package manager (should be set by main install.sh)
        if [ -z "$PKG_MANAGER" ]; then
            if command -v brew >/dev/null 2>&1; then
                PKG_MANAGER="brew"
            elif command -v apt-get >/dev/null 2>&1; then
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
            fi
        fi
        
        case "$PKG_MANAGER" in
            brew)
                brew install fzf 2>/dev/null || {
                    warn "Failed to install fzf binary"
                    return 1
                }
                ;;
            apt)
                sudo apt-get install -y fzf 2>/dev/null || {
                    warn "Failed to install fzf binary"
                    return 1
                }
                ;;
            dnf)
                sudo dnf install -y fzf 2>/dev/null || {
                    warn "Failed to install fzf binary"
                    return 1
                }
                ;;
            yum)
                sudo yum install -y fzf 2>/dev/null || {
                    warn "Failed to install fzf binary"
                    return 1
                }
                ;;
            pacman)
                sudo pacman -S --noconfirm fzf 2>/dev/null || {
                    warn "Failed to install fzf binary"
                    return 1
                }
                ;;
            apk)
                sudo apk add --no-cache fzf 2>/dev/null || {
                    warn "Failed to install fzf binary"
                    return 1
                }
                ;;
            zypper)
                sudo zypper install -y fzf 2>/dev/null || {
                    warn "Failed to install fzf binary"
                    return 1
                }
                ;;
            *)
                warn "Could not install fzf binary for package manager: $PKG_MANAGER"
                return 1
                ;;
        esac
    fi
    
    # Install Fish fzf plugin
    fish -c "fisher install PatrickF1/fzf.fish" 2>/dev/null || {
        warn "fzf.fish plugin installation failed"
        return 1
    }
    
    info "fzf integration installed successfully"
    return 0
}

# --- Main Extras Installation Flow ---
install_extras() {
    echo ""
    echo "=========================================="
    echo "  Optional Extras Installation"
    echo "=========================================="
    echo ""
    
    # Run interactive menu
    if ! run_extras_menu; then
        # User chose to quit
        return 0
    fi
    
    echo ""
    info "Starting extras installation..."
    echo ""
    
    # Install extras in order (Fisher first, as it's a dependency)
    install_fisher_extra
    install_tide_extra
    install_fzf_extra
    
    echo ""
    echo "=========================================="
    echo "  Extras Installation Complete"
    echo "=========================================="
    echo ""
    
    # Show what was installed
    if [ $INSTALL_FISHER -eq 1 ] && fish -c "type -q fisher" >/dev/null 2>&1; then
        echo "✓ Fisher package manager installed"
    fi
    if [ $INSTALL_TIDE -eq 1 ] && fish -c "type -q tide" >/dev/null 2>&1; then
        echo "✓ Tide prompt installed"
        echo "  Run 'tide configure' to customize your prompt"
    fi
    if [ $INSTALL_FZF -eq 1 ] && fish -c "type -q fzf" >/dev/null 2>&1; then
        echo "✓ fzf integration installed"
    fi
    
    echo ""
}

# If script is run directly (not sourced), run the extras installer
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
    install_extras
fi
