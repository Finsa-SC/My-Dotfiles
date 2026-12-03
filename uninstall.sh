#!/bin/bash

# ── Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
DIM='\033[2m'
RESET='\033[0m'

# ── Helpers
info()    { echo -e "${BLUE}${BOLD}[*]${RESET} $*"; }
success() { echo -e "${GREEN}${BOLD}[✓]${RESET} $*"; }
warn()    { echo -e "${YELLOW}${BOLD}[!]${RESET} $*"; }
error()   { echo -e "${RED}${BOLD}[✗]${RESET} $*"; }
skip()    { echo -e "${DIM}[~] $*${RESET}"; }
section() { echo -e "\n${CYAN}${BOLD}══ $* ══${RESET}"; }

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
RICE="$DOTFILES/my-rice"
CONFIG="$RICE/.config"

info "Dotfiles : ${BOLD}$DOTFILES${RESET}"
info "Home     : ${BOLD}$HOME${RESET}"

# ── Helper: remove symlink and restore .bak if present
_unlink_and_restore() {
    local dst="$1"
    local label="${2:-$dst}"

    if [ -L "$dst" ]; then
        rm -f "$dst"
        success "Unlinked ${BOLD}$label${RESET}"
    elif [ -e "$dst" ]; then
        warn "$label is not a symlink, leaving untouched"
        return
    else
        skip "$label (not found)"
    fi

    if [ -e "${dst}.bak" ] || [ -L "${dst}.bak" ]; then
        mv "${dst}.bak" "$dst"
        success "Restored backup ${BOLD}${dst}.bak${RESET} → $dst"
    fi
}

# ── Uninstall yay
uninstall_yay() {
    section "Removing yay"
    if ! command -v yay &>/dev/null; then
        skip "yay not installed"
        return
    fi

    echo -ne "  ${YELLOW}${BOLD}[?]${RESET} Remove ${BOLD}yay${RESET}? (y/N) "
    read -r ans
    if [[ "$ans" =~ ^[Yy]$ ]]; then
        if sudo pacman -Rns --noconfirm yay 2>/dev/null; then
            success "yay removed"
        else
            error "Failed to remove yay"
        fi
    else
        skip "yay kept"
    fi
}

# ── Disable multilib
disable_multilib() {
    section "Disabling multilib"
    if ! grep -q "^\[multilib\]" /etc/pacman.conf; then
        skip "multilib already disabled"
        return
    fi

    echo -ne "  ${YELLOW}${BOLD}[?]${RESET} Disable ${BOLD}[multilib]${RESET} in /etc/pacman.conf? (y/N) "
    read -r ans
    if [[ "$ans" =~ ^[Yy]$ ]]; then
        sudo sed -i '/^\[multilib\]/{n;s/^Include/#Include/}' /etc/pacman.conf
        sudo sed -i 's/^\[multilib\]/#[multilib]/' /etc/pacman.conf
        sudo pacman -Sy
        success "multilib disabled"
    else
        skip "multilib kept"
    fi
}

# ── Remove pentest dirs
remove_pentest() {
    section "Removing pentest dirs"
    local dir="$HOME/.local/share/pentest-sessions"

    if [ ! -d "$dir" ]; then
        skip "pentest-sessions dir not found"
        return
    fi

    if [ -z "$(ls -A "$dir")" ]; then
        rmdir "$dir"
        success "Empty pentest-sessions dir removed"
    else
        echo -ne "  ${YELLOW}${BOLD}[?]${RESET} $dir is not empty. Delete all session data? (y/N) "
        read -r ans
        if [[ "$ans" =~ ^[Yy]$ ]]; then
            rm -rf "$dir"
            success "pentest-sessions dir removed"
        else
            skip "pentest-sessions dir kept"
        fi
    fi
}

# ── Uninstall packages
uninstall_packages() {
    section "Removing packages"

    local pkg_file="$DOTFILES/packages.txt"
    if [ ! -f "$pkg_file" ]; then
        warn "packages.txt not found, skipping"
        return
    fi

    echo -ne "  ${YELLOW}${BOLD}[?]${RESET} Confirm each package removal? [y=ask each / a=remove all / N=skip all] "
    read -r mode
    if [[ ! "$mode" =~ ^[YyAa]$ ]]; then
        skip "Package removal skipped"
        return
    fi

    local remove_all=false
    [[ "$mode" =~ ^[Aa]$ ]] && remove_all=true

    local total=0 removed=0 skipped=0 failed=0

    while IFS= read -r line; do
        [[ -z "$line" || "$line" =~ ^# ]] && continue
        (( total++ ))

        local type arg2 arg3 pkg
        read -r type arg2 arg3 <<< "$line"
        if [[ "$type" == "optional" ]]; then
            type="$arg2"
            pkg="$arg3"
        else
            pkg="$arg2"
        fi

        if [[ "$pkg" == "yay" || "$pkg" == "paru" ]]; then
            skip "$pkg (handled separately)"
            (( skipped++ ))
            continue
        fi

        if ! pacman -Qi "$pkg" &>/dev/null; then
            skip "$pkg (not installed)"
            (( skipped++ ))
            continue
        fi

        local do_remove=false
        if $remove_all; then
            do_remove=true
        else
            echo -ne "  ${YELLOW}${BOLD}[?]${RESET} Remove ${BOLD}$pkg${RESET} ($type)? (y/N) "
            read -r ans
            [[ "$ans" =~ ^[Yy]$ ]] && do_remove=true
        fi

        if $do_remove; then
            info "Removing ${BOLD}$pkg${RESET}..."
            if sudo pacman -Rns --noconfirm "$pkg" 2>/dev/null; then
                success "$pkg"
                (( removed++ ))
            else
                error "$pkg (failed — may be required by another package)"
                (( failed++ ))
            fi
        else
            skip "$pkg (kept)"
            (( skipped++ ))
        fi
    done < "$pkg_file"

    echo ""
    echo -e "  ${GREEN}removed: $removed${RESET}  ${DIM}skipped: $skipped${RESET}  ${RED}failed: $failed${RESET}  ${DIM}total: $total${RESET}"
}

# ── Remove copied wallpapers (leaves user's own wallpapers & ~/Documents, ~/Downloads intact)
remove_wallpapers() {
    section "Removing rice wallpapers"

    local wp_src="$CONFIG/Wallpapers"
    local wp_dst_dir="$HOME/Pictures/Wallpapers"

    if [ ! -d "$wp_src" ] || [ ! -d "$wp_dst_dir" ]; then
        skip "No wallpapers to remove"
        return
    fi

    local count=0
    for f in "$wp_src"/*; do
        [ -f "$f" ] || continue
        local name dst
        name=$(basename "$f")
        dst="$wp_dst_dir/$name"
        if [ -f "$dst" ]; then
            rm -f "$dst"
            success "Removed ${BOLD}$name${RESET}"
            (( count++ ))
        fi
    done

    rmdir "$wp_dst_dir" 2>/dev/null && success "Removed empty $wp_dst_dir"
    [ "$count" -eq 0 ] && skip "No rice wallpapers found in $wp_dst_dir"
}

# ── Unlink Nano config
unlink_nano() {
    section "Unlinking Nano config"
    _unlink_and_restore "$HOME/.nanorc" ".nanorc"
}

# ── Unlink Vim config
unlink_vim() {
    section "Unlinking Vim config"
    _unlink_and_restore "$HOME/.vimrc" ".vimrc"
}

# ── Remove fastfetch config
remove_fastfetch() {
    section "Removing fastfetch config"
    local out_dir="$HOME/.config/fastfetch"
    local out="$out_dir/config.jsonc"

    if [ -f "$out" ]; then
        rm -f "$out"
        success "Removed $out"
        rmdir "$out_dir" 2>/dev/null && success "Removed empty $out_dir"
    else
        skip "fastfetch config not found"
    fi
}

# ── Remove SDDM theme & config
remove_sddm() {
    section "Removing SDDM theme"

    local theme_name="elaina-sddm"
    local sddm_dst="/usr/share/sddm/themes/$theme_name"
    local sddm_conf="/etc/sddm.conf.d/elaina-sddm.conf"

    if [ -d "$sddm_dst" ]; then
        sudo rm -rf "$sddm_dst"
        success "Removed $sddm_dst"
    else
        skip "SDDM theme not found"
    fi

    if [ -f "$sddm_conf" ]; then
        sudo rm -f "$sddm_conf"
        success "Removed $sddm_conf"
    else
        skip "SDDM config not found"
    fi

    if systemctl is-enabled sddm &>/dev/null; then
        echo -ne "  ${YELLOW}${BOLD}[?]${RESET} Disable ${BOLD}sddm${RESET} systemd service? (y/N) "
        read -r ans
        if [[ "$ans" =~ ^[Yy]$ ]]; then
            sudo systemctl disable sddm
            success "SDDM service disabled"
        else
            skip "SDDM service kept enabled"
        fi
    fi
}

# ── Remove sudoers
remove_sudoers() {
    section "Removing sudoers"
    local sudoers_file="/etc/sudoers.d/my-rice"

    if [ -f "$sudoers_file" ]; then
        sudo rm -f "$sudoers_file"
        success "Removed $sudoers_file"
    else
        skip "sudoers file not found"
    fi
}

# ── Unlink hypr → hypr-custom
unlink_hypr() {
    section "Unlinking hypr"
    _unlink_and_restore "$HOME/.config/hypr" "hypr"
}

# ── Unlink configs
unlink_configs() {
    section "Unlinking configs"

    if [ ! -d "$CONFIG" ]; then
        warn "No .config dir found at $CONFIG"
        return
    fi

    local skip_list=("Wallpapers" "fastfetch" "assets" "fish-sandbox" "vim")

    for src in "$CONFIG"/*/; do
        local name dst
        name=$(basename "$src")

        local should_skip=false
        for s in "${skip_list[@]}"; do
            [ "$name" = "$s" ] && should_skip=true && break
        done

        if $should_skip; then
            skip "$name (handled separately)"
            continue
        fi

        dst="$HOME/.config/$name"
        _unlink_and_restore "$dst" "$name"
    done
}

# ── Unlink assets
unlink_assets() {
    section "Unlinking assets"
    _unlink_and_restore "$HOME/.config/assets" "assets"
}

# ── Remove fish-sandbox config
unlink_fish_sandbox() {
    section "Removing fish-sandbox"
    local base="$HOME/.config/fish-sandbox"

    if [ ! -d "$base" ]; then
        skip "fish-sandbox not found"
        return
    fi

    rm -f "$base/ascii.txt"
    rm -f "$base/fish/config.fish"
    rm -f "$base/fish/conf.d/notify_broker.fish"

    rmdir "$base/fish/conf.d" 2>/dev/null
    rmdir "$base/fish" 2>/dev/null
    rmdir "$base" 2>/dev/null
    success "fish-sandbox files removed"
}

# ── Unlink root-level rice assets
unlink_rice_assets() {
    local assets_dir="$RICE/assets"
    if [ ! -d "$assets_dir" ]; then
        return
    fi

    section "Unlinking rice assets"
    for file in "$assets_dir"/*; do
        [ -f "$file" ] || continue
        local name
        name=$(basename "$file")
        _unlink_and_restore "$HOME/$name" "~/$name"
    done
}

# ── Remove sandbox container images
remove_sandbox_image() {
    section "Removing sandbox images"

    if ! command -v podman &>/dev/null; then
        skip "podman not found"
        return
    fi

    for variant in arch debian; do
        local image="localhost/${variant}-fish"
        if podman image exists "$image" 2>/dev/null; then
            if podman rmi "$image"; then
                success "Removed $image"
            else
                warn "Failed to remove $image"
            fi
        else
            skip "$image (not found)"
        fi
    done
}

# ── Main
case "${1:-all}" in
    packages)  uninstall_packages ;;
    links)     unlink_hypr; unlink_configs; unlink_assets; unlink_rice_assets; unlink_fish_sandbox ;;
    dirs)      remove_wallpapers ;;
    sandbox)   remove_sandbox_image ;;
    fastfetch) remove_fastfetch ;;
    sddm)      remove_sddm ;;
    sudoers)   remove_sudoers ;;
    pentest)   remove_pentest ;;
    nano)      unlink_nano ;;
    vim)       unlink_vim ;;
    yay)       uninstall_yay ;;
    multilib)  disable_multilib ;;
    all)
        echo -ne "${YELLOW}${BOLD}[!]${RESET} Uninstall all rice configs and optionally packages? (y/N) "
        read -r confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            info "Aborted."
            exit 0
        fi

        unlink_hypr
        unlink_configs
        unlink_assets
        unlink_rice_assets
        unlink_fish_sandbox
        unlink_nano
        unlink_vim
        remove_fastfetch
        remove_wallpapers
        remove_sddm
        remove_sudoers
        remove_pentest
        remove_sandbox_image
        uninstall_packages
        uninstall_yay
        disable_multilib
        ;;
    *)
        echo -e "Usage: ${BOLD}$0${RESET} [all|packages|links|dirs|sandbox|fastfetch|sddm|sudoers|pentest|nano|vim|yay|multilib]"
        exit 1
        ;;
esac

echo ""
success "${BOLD}Uninstallation complete!${RESET}"
