#!/usr/bin/env bash

# Exit on interrupt
trap 'echo -e "\n${RED}[!] Interrupted. Exiting.${RESET}\n"; exit 130' INT

INSTALL_STATUS="none"
AUTO_YES=0
DRY_RUN=0
START_TIME=$(date +%s)
START_DATE=$(date '+%Y-%m-%d %H:%M:%S')

# Parse arguments
for arg in "$@"; do
    case "$arg" in
        --yes|--ci|--non-interactive) AUTO_YES=1 ;;
        --dry-run|--test|--dry)
            DRY_RUN=1
            echo -e "\033[0;33m⚠ DRY RUN MODE — No changes will be made\033[0m\n"
            ;;
    esac
done

# Nothing/Glyph Aesthetic Colors
RED='\033[0;31m'          # #D71921 equivalent
BRIGHT_RED='\033[1;31m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
DIM='\033[0;38;5;245m'    # Dim gray for secondary text
RESET='\033[0m'

# Banner
clear
echo -e "${BRIGHT_RED}"
cat << "EOF"
  █████╗ ██████╗  ██████╗██╗  ██╗    ██╗███╗   ██╗███████╗████████╗ █████╗ ██╗     ██╗
 ██╔══██╗██╔══██╗██╔════╝██║  ██║    ██║████╗  ██║██╔════╝╚══██╔══╝██╔══██╗██║     ██║
 ███████║██████╔╝██║     ███████║    ██║██╔██╗ ██║███████╗   ██║   ███████║██║     ██║
 ██╔══██║██╔══██╗██║     ██╔══██║    ██║██║╚██╗██║╚════██║   ██║   ██╔══██║██║     ██║
 ██║  ██║██║  ██║╚██████╗██║  ██║    ██║██║ ╚████║███████║   ██║   ██║  ██║███████╗████████╗
 ╚═╝  ╚═╝╚═╝  ╚═╝ ╚═════╝╚═╝  ╚═╝    ╚═╝╚═╝  ╚═══╝╚══════╝   ╚═╝   ╚═╝  ╚═╝╚══════╝╚═══════╝
EOF
echo -e "${RESET}"
echo -e "${WHITE}═══════════════════════════════════════════════════════════════════════════════${RESET}"
echo -e "${CYAN}   > ARCH LINUX DOTFILES INSTALLER  |  ${START_DATE}${RESET}"
echo -e "${WHITE}═══════════════════════════════════════════════════════════════════════════════${RESET}\n"

if [[ $DRY_RUN -eq 1 ]]; then
    echo -e "${DIM}╔══════════════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${DIM}║  > DRY RUN MODE — This is a simulation. No changes will be made. ║${RESET}"
    echo -e "${DIM}╚══════════════════════════════════════════════════════════════════╝${RESET}\n"
fi

log() {
    local level="$1"; shift
    case "$level" in
        INFO)    color="$CYAN" ;;
        WARN)    color="\033[0;33m" ;;
        ERROR)   color="$RED" ;;
        SUCCESS) color="$BRIGHT_RED" ;;
        *)       color="$RESET" ;;
    esac
    echo -e "${color}[${level}]${RESET} $*"
}

confirm() {
    local msg="$1"
    if [[ $AUTO_YES -eq 1 ]]; then
        log INFO "[auto] $msg → yes"
        return 0
    fi
    if [[ $DRY_RUN -eq 1 ]]; then
        log INFO "[dry-run] $msg → simulating yes"
        return 0
    fi
    gum confirm --default=false "$msg"
}

if [[ "$EUID" -eq 0 ]]; then
    log ERROR "This script must NOT be run as root."
    exit 1
fi

DISCLAIMER=$(gum style \
  --border double \
  --border-foreground 1 \
  --padding "1 2" \
  --bold \
"⚠️  DISCLAIMER

This script modifies system files and may overwrite or delete existing configs.
Backup ~/.config and ~/.local before proceeding.

Proceed at your OWN RISK."
)

confirm "$DISCLAIMER

Do you understand the risks and want to continue?" || exit 1

# --- 1. Prerequisites ---
log INFO "Installing prerequisites..."
if [[ $DRY_RUN -eq 1 ]]; then
    log INFO "[dry-run] Would install: stow gum git zsh base-devel"
else
    sudo pacman -S --needed --noconfirm stow gum git zsh base-devel
fi

currentDir="$(dirname "$(readlink -f "$0")")"
cd "$currentDir" || exit 1

# --- 2. Source Package Lists ---
source "$currentDir/packages/pkg_utils.sh" 2>/dev/null || log WARN "pkg_utils.sh not found"
source "$currentDir/packages/pkg_dev_tools.sh" 2>/dev/null || log WARN "pkg_dev_tools.sh not found"
source "$currentDir/packages/pkg_optional.sh" 2>/dev/null || log WARN "pkg_optional.sh not found"
source "$currentDir/packages/pkg_gpu.sh" 2>/dev/null || log WARN "pkg_gpu.sh not found"
source "$currentDir/packages/pkg_aur.sh" 2>/dev/null || log WARN "pkg_aur.sh not found"
source "$currentDir/packages/pkg_desktop.sh" 2>/dev/null || log WARN "pkg_desktop.sh not found"

# --- 3. Stow & Shell Configuration ---
if confirm "Proceed with system configuration (stow, shell)?"; then
    if [[ $DRY_RUN -eq 1 ]]; then
        log INFO "[dry-run] Would stow dotfiles to \$HOME with --no-folding"
    else
        log INFO "Detecting conflicts..."
        # Explicitly target $HOME to prevent accidental stowing in wrong directories
        conflicts=$(stow . -t "$HOME" --no-folding -nv 2>&1 | sed -n 's/.*existing target \(.*\) since neither.*/\1/p')

        if [[ -z "$conflicts" ]]; then
            log INFO "No conflicts. Running stow..."
            stow . -t "$HOME" --no-folding && log SUCCESS "Dotfiles stowed successfully" || log ERROR "Stow failed"
        else
            log WARN "These paths conflict and will be removed:"
            printf '  %s\n' $conflicts
            read -rp "Proceed with deleting these files? (y/N): " ok
            if [[ "$ok" =~ ^[Yy]$ ]]; then
                for path in $conflicts; do
                    if [[ -n "$path" && "$path" != "/" ]]; then
                        rm -rf "$HOME/$path" && log INFO "Deleted $path"
                    fi
                done
                stow . -t "$HOME" --no-folding && log SUCCESS "Dotfiles stowed with overwrite." || log ERROR "Stow failed"
            else
                log WARN "Aborted."
                exit 1
            fi
        fi
    fi

    log INFO "Changing default shell to ZSH..."
    if [[ $DRY_RUN -eq 1 ]]; then
        log INFO "[dry-run] Would change shell to zsh"
    elif [[ "$SHELL" != "$(command -v zsh)" ]]; then
        chsh -s "$(command -v zsh)" && log SUCCESS "Shell set to zsh" || log ERROR "Could not set shell"
    else
        log INFO "zsh is already the default shell"
    fi
else
    log ERROR "Aborted stow. Exiting."
    exit 1
fi

# --- 4. Package Installation ---
ALL_PKGS=(
    "${DEV_PKGS[@]}"
    "${OPTIONAL_PKGS[@]}"
    "${GPU_PKGS[@]}"
    "${UTILITY_PKGS[@]}"
    "${AUR_PKGS[@]}"
    "${pkg_desktop[@]}"
)

if [[ ${#ALL_PKGS[@]} -gt 0 ]]; then
    if confirm "Install all the selected packages?"; then
        log INFO "Installing selected packages..."
        if [[ $DRY_RUN -eq 1 ]]; then
            log INFO "[dry-run] Would install: ${ALL_PKGS[*]}"
        else
            if ! command -v paru >/dev/null 2>&1; then
                log INFO "Installing Paru (AUR helper)..."
                # base-devel is now guaranteed to be installed from step 1
                git clone https://aur.archlinux.org/paru.git /tmp/paru
                (cd /tmp/paru && makepkg -sri --noconfirm)
                rm -rf /tmp/paru
            fi

            if paru -Syu --needed --noconfirm "${ALL_PKGS[@]}"; then
                INSTALL_STATUS="complete"
            else
                INSTALL_STATUS="failed"
            fi
        fi
    else
        log WARN "Package installation skipped"
        INSTALL_STATUS="partial"
    fi
else
    log WARN "No packages selected"
    INSTALL_STATUS="partial"
fi

# --- 5. System Services (keyd) ---
if command -v keyd >/dev/null 2>&1; then
    if confirm "Configure and enable keyd?"; then
        if [[ $DRY_RUN -eq 1 ]]; then
            log INFO "[dry-run] Would setup keyd"
        else
            log INFO "Setting up keyd..."
            sudo cp "$currentDir/system/etc/keyd/default.conf" /etc/keyd/
            sudo systemctl enable --now keyd.service && log SUCCESS "keyd enabled" || log ERROR "keyd setup failed"
        fi
    fi
fi

# --- 6. SDDM Theme Automation ---
if confirm "Configure and enable SDDM with the 'glyph' theme?"; then
    if [[ $DRY_RUN -eq 1 ]]; then
        log INFO "[dry-run] Would setup SDDM theme"
    else
        log INFO "Setting up SDDM theme..."
        sudo mkdir -p /usr/share/sddm/themes
        # -L dereferences symlinks, ensuring fonts are copied as actual files
        sudo cp -rL "$currentDir/system/usr/share/sddm/themes/glyph" /usr/share/sddm/themes/

        sudo mkdir -p /etc/sddm.conf.d
        echo -e "[Theme]\nCurrent=glyph" | sudo tee /etc/sddm.conf.d/theme.conf > /dev/null

        # Prevent display manager conflicts
        for dm in lightdm greetd lxdm; do
            sudo systemctl disable "$dm.service" 2>/dev/null || true
        done

        sudo systemctl enable sddm.service && log SUCCESS "SDDM configured and enabled" || log ERROR "SDDM setup failed"
    fi
fi

# --- 7. Completion ---
END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))
HOURS=$((ELAPSED / 3600))
MINUTES=$(((ELAPSED % 3600) / 60))
SECONDS=$((ELAPSED % 60))

echo -e "\n${WHITE}═══════════════════════════════════════════════════════════════════${RESET}"
echo -e "${BRIGHT_RED}  • COMPLETED IN: ${HOURS}h ${MINUTES}m ${SECONDS}s${RESET}"
echo -e "${WHITE}═══════════════════════════════════════════════════════════════════${RESET}\n"

if [[ $DRY_RUN -eq 1 ]]; then
    echo -e "\033[0;33m⚠ This was a DRY RUN. No changes were made.\033[0m"
    echo -e "\033[0;33m  Remove --dry-run flag to execute for real.\033[0m\n"
fi

case "$INSTALL_STATUS" in
    complete)
        gum style --border rounded --border-foreground 1 --padding "1 2" --bold \
        "✔ Installation Complete!
All selected packages were installed successfully.
You may now reboot the system for all changes to apply."
        ;;
    partial)
        gum style --border rounded --border-foreground 3 --padding "1 2" --bold \
        "⚠ Setup Finished (Partial)
Some steps were skipped or failed."
        ;;
    failed)
        gum style --border rounded --border-foreground 1 --padding "1 2" --bold \
        "✖ Installation Failed
Check the logs above for details."
        ;;
    *)
        gum style --bold "Finished."
        ;;
esac
