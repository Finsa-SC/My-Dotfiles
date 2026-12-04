#!/bin/bash

# ── Install yay
install_yay() {
    if command -v yay &>/dev/null; then
        skip "yay already installed"
        return
    fi

    section "Installing yay"
    info "Building yay from AUR..."

    sudo pacman -S --noconfirm --needed git base-devel

    local tmp
    tmp=$(mktemp -d)
    git clone https://aur.archlinux.org/yay.git "$tmp/yay"
    (cd "$tmp/yay" && makepkg -si --noconfirm)
    rm -rf "$tmp"

    if command -v yay &>/dev/null; then
        success "yay installed"
    else
        error "yay installation failed"
        exit 1
    fi
}

# ── Enable multilib
enable_multilib() {
    if grep -q "^\[multilib\]" /etc/pacman.conf; then
        skip "multilib already enabled"
        return
    fi

    section "Enabling multilib"
    sudo sed -i '/^#\[multilib\]/{n;s/^#Include/Include/}' /etc/pacman.conf
    sudo sed -i 's/^#\[multilib\]/\[multilib\]/' /etc/pacman.conf
    sudo pacman -Sy
    success "multilib enabled"
}

# ── Install packages
install_packages() {
    section "Installing packages"

    local pkg_file="$DOTFILES/packages.txt"
    if [ ! -f "$pkg_file" ]; then
        warn "packages.txt not found, skipping"
        return
    fi

    grep -qE '^(aur|yay|optional (aur|yay)) ' "$pkg_file" && install_yay
    grep -qE '^(pacman|optional pacman) lib32' "$pkg_file" && enable_multilib

    local aur_helper=""
    for h in yay paru; do
        command -v $h &>/dev/null && aur_helper=$h && break
    done

    local total=0 installed=0 skipped=0 failed=0

    _install_pacman() {
        local pkg="$1"
        if pacman -Qi "$pkg" &>/dev/null; then
            skip "$pkg (already installed)"
            (( skipped++ ))
        else
            info "Installing ${BOLD}$pkg${RESET}..."
            if sudo pacman -S --noconfirm --needed "$pkg" 2>/dev/null; then
                success "$pkg"
                (( installed++ ))
            else
                error "$pkg (failed)"
                (( failed++ ))
            fi
        fi
    }

    _install_aur() {
        local pkg="$1"
        if [ -z "$aur_helper" ]; then
            error "$pkg (no AUR helper found)"
            (( failed++ ))
            return
        fi
        if pacman -Qi "$pkg" &>/dev/null; then
            skip "$pkg (already installed)"
            (( skipped++ ))
        else
            info "Installing ${BOLD}$pkg${RESET} ${DIM}(AUR)${RESET}..."
            if $aur_helper -S --noconfirm --needed "$pkg" 2>/dev/null; then
                success "$pkg"
                (( installed++ ))
            else
                error "$pkg (failed)"
                (( failed++ ))
            fi
        fi
    }

    while IFS= read -r line; do
        [[ -z "$line" || "$line" =~ ^# ]] && continue
        (( total++ ))

        local type arg2 arg3
        read -r type arg2 arg3 <<< "$line"

        case "$type" in
            pacman)
                _install_pacman "$arg2"
                ;;
            aur|yay)
                if [[ "$arg2" == "yay" || "$arg2" == "paru" ]]; then
                    skip "$arg2 (handled separately)"
                    (( skipped++ ))
                    continue
                fi
                _install_aur "$arg2"
                ;;
            optional)
                local src="$arg2"
                local pkg="$arg3"
                echo -ne "  ${YELLOW}${BOLD}[?]${RESET} Install optional ${BOLD}$pkg${RESET} ($src)? (y/N) "
                read -r ans
                if [[ "$ans" =~ ^[Yy]$ ]]; then
                    case "$src" in
                        pacman)  _install_pacman "$pkg" ;;
                        aur|yay) _install_aur "$pkg" ;;
                        *)
                            warn "Unknown optional source '${BOLD}$src${RESET}' for $pkg, skipping"
                            (( skipped++ ))
                            ;;
                    esac
                else
                    skip "$pkg (skipped)"
                    (( skipped++ ))
                fi
                ;;
            *)
                warn "Unknown type '${BOLD}$type${RESET}' for $arg2, skipping"
                ;;
        esac
    done < "$pkg_file"

    echo ""
    echo -e "  ${GREEN}installed: $installed${RESET}  ${DIM}skipped: $skipped${RESET}  ${RED}failed: $failed${RESET}  ${DIM}total: $total${RESET}"
}