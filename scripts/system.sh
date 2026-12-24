#!/bin/bash

# ── Setup SDDM
setup_sddm() {
    section "Setting up SDDM"

    local theme_name="elaina-sddm"
    local sddm_src="$RICE/.config/sddm/theme"
    local sddm_dst="/usr/share/sddm/themes/$theme_name"

    if [ ! -d "$sddm_src" ]; then
        warn "No SDDM theme found at $sddm_src, skipping"
        return
    fi

    if [ -d "$sddm_dst" ]; then
        sudo rm -rf "$sddm_dst"
    fi

    sudo cp -r "$sddm_src" "$sddm_dst"
    success "SDDM theme copied → $sddm_dst"

    sudo mkdir -p /etc/sddm.conf.d/
    printf '[Theme]\nCurrent=%s\n' "$theme_name" | sudo tee /etc/sddm.conf.d/elaina-sddm.conf > /dev/null
    success "SDDM config → /etc/sddm.conf.d/elaina-sddm.conf"

    sudo systemctl enable sddm
    success "SDDM service enabled"
}

# ── Setup sudoers
setup_sudoers() {
    section "Setting up sudoers"

    echo -e "${YELLOW}This will modify sudoers configuration.${NC}"
    echo "It allows the following commands to run without a password:"
    echo "  - systemctl hibernate"
    echo "  - systemctl suspend"
    echo
    echo "Some Utilities features may not work properly if this is disabled."
    echo

    local answer
    read -r -p "Do you want to configure sudoers? [y/N]: " answer

    case "${answer,,}" in
        y|yes)
            ;;
        *)
            warn "Skipping sudoers configuration"
            warn "Some Utilities features may not work properly"
            return 0
            ;;
    esac

    local user="${SUDO_USER:-$USER}"
    local rules=(
        "$user ALL=(ALL) NOPASSWD: /usr/bin/systemctl hibernate"
        "$user ALL=(ALL) NOPASSWD: /usr/bin/systemctl suspend"
    )

    local sudoers_file="/etc/sudoers.d/my-rice"

    if ! printf '%s\n' "${rules[@]}" | sudo tee "$sudoers_file" > /dev/null; then
        error "Failed to write sudoers configuration"
        return 1
    fi

    if ! sudo chmod 440 "$sudoers_file"; then
        error "Failed to set sudoers permissions"
        return 1
    fi

    success "sudoers → $sudoers_file"
}

# ── Setup pentest dirs
setup_pentest() {
    section "Setting up pentest dirs"
    mkdir -p "$HOME/.local/share/pentest-sessions"
    success "pentest-sessions dir created"
}

# ── Setup sandbox container images
setup_sandbox_image() {
    section "Setting up sandbox images"

    if ! command -v podman &>/dev/null; then
        warn "podman not found, skipping sandbox image builds"
        return
    fi

    local containers_dir="$DOTFILES/containers"

    for variant in arch debian; do
        local containerfile="$containers_dir/Containerfile-$variant"
        local image="localhost/${variant}-eph"

        if [ ! -f "$containerfile" ]; then
            warn "$containerfile not found, skipping $variant image"
            continue
        fi

        info "Building $image..."
        if podman build -t "$image" -f "$containerfile" "$containers_dir"; then
            success "$image built"
        else
            warn "Failed to build $image"
        fi
    done
}

# ── Setup custom cursor (Moga-Dark)
setup_cursor() {
    section "Setting up cursor (Moga-Dark)"

    local cursor_name="Moga-Dark"
    local cursor_size="28"
    local icons_dir="$HOME/.local/share/icons"
    local dst_dir="$icons_dir/$cursor_name"

    local script_dir
    script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
    local source_archive="$script_dir/my-rice/.config/assets/cursors/Moga-Dark.zip"

    if [ ! -s "$source_archive" ]; then
        warn "Cursor archive not found or empty: $source_archive"
        return
    fi

    mkdir -p "$icons_dir"

    local tmp_dir
    tmp_dir=$(mktemp -d) || {
        warn "Failed to create temporary directory"
        return
    }

    local extract_dir="$tmp_dir/extracted"
    mkdir -p "$extract_dir"

    info "Extracting ${BOLD}$cursor_name${RESET}..."
    if ! unzip -q "$source_archive" -d "$extract_dir"; then
        warn "Failed to extract cursor archive"
        rm -rf "$tmp_dir"
        return
    fi

    local src_theme_dir=""
    if [ -d "$extract_dir/$cursor_name" ]; then
        src_theme_dir="$extract_dir/$cursor_name"
    else
        src_theme_dir=$(find "$extract_dir" -maxdepth 3 -type d \
            \( -iname "*moga*dark*" -o -iname "moga-dark" \) -print -quit)

        if [ -z "$src_theme_dir" ]; then
            local found_index
            found_index=$(find "$extract_dir" -maxdepth 3 -name "index.theme" -print -quit)
            [ -n "$found_index" ] && src_theme_dir="$(dirname "$found_index")"
        fi
    fi

    if [ -z "$src_theme_dir" ] || [ ! -d "$src_theme_dir" ]; then
        warn "$cursor_name folder not found inside archive"
        rm -rf "$tmp_dir"
        return
    fi

    rm -rf "$dst_dir"
    if ! cp -r "$src_theme_dir" "$dst_dir"; then
        warn "Failed to copy $cursor_name into $dst_dir"
        rm -rf "$tmp_dir"
        return
    fi

    rm -rf "$tmp_dir"
    success "$cursor_name copied → $dst_dir"

    # Set default fallback for X11/XWayland.
    mkdir -p "$icons_dir/default"
    printf '[Icon Theme]\nName=Default\nComment=Default Cursor Theme\nInherits=%s\n' \
        "$cursor_name" > "$icons_dir/default/index.theme"
    success "Default cursor theme set → $icons_dir/default/index.theme"

    if command -v gsettings &>/dev/null; then
        gsettings set org.gnome.desktop.interface cursor-theme "$cursor_name" 2>/dev/null || true
        gsettings set org.gnome.desktop.interface cursor-size "$cursor_size" 2>/dev/null || true
    fi

    if command -v hyprctl &>/dev/null && [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
        hyprctl setcursor "$cursor_name" "$cursor_size" >/dev/null 2>&1 || true
    fi
}

# ── Setup Quickshell lockscreen PAM
setup_qs_lock() {
    section "Setting up Quickshell lockscreen PAM"

    local pam_file="/etc/pam.d/qs-lock"
    local pam_config

    # Quickshell PamContext currently uses the auth stack.
    pam_config=$(cat <<'EOF'
#%PAM-1.0
auth required pam_unix.so
EOF
)

    if [ -f "$pam_file" ] && [ "$(sudo cat "$pam_file")" = "$pam_config" ]; then
        info "PAM configuration already up to date"
        return
    fi

    if ! printf '%s\n' "$pam_config" | sudo tee "$pam_file" > /dev/null; then
        warn "Failed to create PAM configuration"
        return
    fi

    sudo chmod 644 "$pam_file"
    success "PAM configuration created → $pam_file"
}

# ── Setup Hyprexpo
setup_hyprexpo() {
    info "Setting up Hyprexpo..."

    local repo="https://github.com/sandwichfarm/hyprexpo"

    if ! hyprpm list 2>/dev/null | grep -q "hyprexpo"; then
        yes | hyprpm add "$repo" || {
            error "Failed to add Hyprexpo repository"
            return 1
        }
    fi

    hyprpm enable hyprexpo || {
        error "Failed to enable Hyprexpo"
        return 1
    }

    hyprpm reload || {
        error "Failed to reload Hyprland plugins"
        return 1
    }

    success "Hyprexpo installed and enabled"
}
