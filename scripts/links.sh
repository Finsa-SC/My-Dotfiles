#!/bin/bash

# ── Init home directories
init_dirs() {
    section "Initializing directories"

    local dirs=(
        "$HOME/Pictures/Wallpapers"
        "$HOME/Pictures/Screenshots"
        "$HOME/Documents"
        "$HOME/Downloads"
    )

    for d in "${dirs[@]}"; do
        if [ -d "$d" ]; then
            skip "$d (already exists)"
        else
            mkdir -p "$d"
            success "Created ${BOLD}$d${RESET}"
        fi
    done
}

# ── Copy wallpapers
move_wallpapers() {
    section "Copying wallpapers"

    local wp_src="$CONFIG/Wallpapers"
    if [ ! -d "$wp_src" ]; then
        warn "No Wallpapers dir found at $wp_src, skipping"
        return
    fi

    local count=0
    for f in "$wp_src"/*; do
        [ -f "$f" ] || continue
        local name
        name=$(basename "$f")
        local dst="$HOME/Pictures/Wallpapers/$name"
        if [ -e "$dst" ]; then
            skip "$name (already exists)"
        else
            cp "$f" "$dst"
            success "${BOLD}$name${RESET} ${DIM}→ ~/Pictures/Wallpapers/${RESET}"
            (( count++ ))
        fi
    done

    [ "$count" -eq 0 ] && skip "No new wallpapers to copy" || success "Copied $count wallpaper(s)"
}

# ── Setup fastfetch
setup_fastfetch() {
    section "Setting up fastfetch"

    local template="$CONFIG/fastfetch/config.jsonc.template"
    local out_dir="$HOME/.config/fastfetch"
    local out="$out_dir/config.jsonc"

    if [ ! -f "$template" ]; then
        warn "fastfetch template not found at $template, skipping"
        return
    fi

    mkdir -p "$out_dir"
    sed "s|HOMEPATH|$HOME|g" "$template" > "$out"
    success "fastfetch config → $out"
}

# ── Setup nano config
setup_nano() {
    section "Linking Nano config"

    local src="$CONFIG/nano/nanorc"
    local dst="$HOME/.nanorc"

    if [ ! -f "$src" ]; then
        warn "Nano source config not found at $src, skipping"
        return
    fi

    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        warn "Backing up .nanorc → .nanorc.bak"
        mv "$dst" "${dst}.bak"
    fi

    ln -sfn "$src" "$dst"
    success "nano config ${DIM}→ $dst${RESET}"
}

# ── Setup vim config
setup_vim() {
    section "Linking Vim config"

    local src="$CONFIG/vim/vimrc"
    local dst="$HOME/.vimrc"

    if [ ! -f "$src" ]; then
        warn "Vim source config not found at $src, skipping"
        return
    fi

    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        warn "Backing up .vimrc → .vimrc.bak"
        mv "$dst" "${dst}.bak"
    fi

    ln -sfn "$src" "$dst"
    success "vim config ${DIM}→ $dst${RESET}"
}

link_obs_script() {
    section "Linking OBS recording indicator"

    local src="$CONFIG/obs-studio/scripts/recording-indicator.lua"
    local obs_config="${XDG_CONFIG_HOME:-$HOME/.config}/obs-studio"
    local dst_dir="$obs_config/scripts"
    local dst="$dst_dir/recording-indicator.lua"
    local basic_ini="$obs_config/basic.ini"
    local scenes_dir="$obs_config/basic/scenes"

    if [ ! -f "$src" ]; then
        warn "OBS recording indicator not found, skipping"
        return 0
    fi

    mkdir -p "$dst_dir"

    # Preserve an existing regular file.
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        mv "$dst" "${dst}.bak"
    fi

    ln -sfn "$src" "$dst"
    success "OBS script symlink created"

    # OBS must be closed before editing its Scene Collection.
    if pgrep -x obs >/dev/null || pgrep -x obs-studio >/dev/null; then
        warn "OBS is running. Close OBS and rerun the installer to register the script."
        return 0
    fi

    if [ ! -f "$basic_ini" ]; then
        warn "OBS basic.ini not found, skipping registration"
        return 0
    fi

    python3 - "$basic_ini" "$scenes_dir" "$dst" <<'PY'
import configparser
import json
import os
import shutil
import sys
import tempfile

basic_ini, scenes_dir, script_path = sys.argv[1:]

config = configparser.ConfigParser()
config.optionxform = str

if not config.read(basic_ini):
    raise SystemExit("Cannot read OBS basic.ini")

collection = config.get(
    "Basic",
    "SceneCollectionFile",
    fallback=""
).strip()

if not collection:
    collection = config.get(
        "Basic",
        "SceneCollection",
        fallback=""
    ).strip()

if not collection:
    raise SystemExit("Cannot determine active Scene Collection")

if not collection.endswith(".json"):
    collection += ".json"

scene_file = os.path.join(scenes_dir, collection)

if not os.path.isfile(scene_file):
    raise SystemExit(f"Scene Collection not found: {scene_file}")

with open(scene_file, encoding="utf-8") as f:
    data = json.load(f)

modules = data.setdefault("modules", {})
scripts = modules.setdefault("scripts-tool", [])

if not isinstance(scripts, list):
    raise SystemExit("Invalid scripts-tool configuration")

script_path = os.path.abspath(script_path)

# Avoid duplicate registration.
registered = any(
    os.path.realpath(item.get("path", "")) == os.path.realpath(script_path)
    for item in scripts
    if isinstance(item, dict)
)

if registered:
    print("Recording indicator is already registered.")
    raise SystemExit(0)

scripts.append({
    "path": script_path,
    "settings": {}
})

# Keep a backup before changing the collection.
shutil.copy2(scene_file, scene_file + ".bak")

fd, temp_path = tempfile.mkstemp(
    dir=os.path.dirname(scene_file),
    suffix=".tmp"
)

try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=4, ensure_ascii=False)
        f.write("\n")

    shutil.copystat(scene_file, temp_path)
    os.replace(temp_path, scene_file)
except Exception:
    if os.path.exists(temp_path):
        os.unlink(temp_path)
    raise

print(f"Registered recording indicator in {collection}")
PY

    if [ $? -eq 0 ]; then
        success "OBS recording indicator registered"
    else
        error "Failed to register OBS recording indicator"
    fi
}

# ── Symlink configs
link_configs() {
    section "Linking configs"

    if [ ! -d "$CONFIG" ]; then
        warn "No .config dir found at $CONFIG"
        return
    fi

    local skip_list=(
        "Wallpapers"
        "fastfetch"
        "assets"
        "fish-sandbox"
        "vim"
        "sddm"
        "obs-studio"
    )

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

        if [ -e "$dst" ] && [ ! -L "$dst" ]; then
            warn "Backing up ${BOLD}$name${RESET} → ${name}.bak"
            mv "$dst" "${dst}.bak"
        fi

        ln -sfn "$src" "$dst"
        success "${BOLD}$name${RESET} ${DIM}→ $dst${RESET}"
    done

    # OBS: link only the Lua script, preserve existing OBS config
    link_obs_script
}

# ── Link assets
link_assets() {
    section "Linking assets"

    local assets_src="$CONFIG/assets"
    if [ ! -d "$assets_src" ]; then
        warn "No assets dir found at $assets_src, skipping"
        return
    fi

    local dst="$HOME/.config/assets"
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        warn "Backing up assets → assets.bak"
        mv "$dst" "${dst}.bak"
    fi

    ln -sfn "$assets_src" "$dst"
    success "assets ${DIM}→ ~/.config/assets${RESET}"
}

# ── Link hypr → hypr-custom
link_hypr() {
    section "Linking hypr"

    local src="$HOME/.config/hypr-custom"
    local dst="$HOME/.config/hypr"

    if [ ! -d "$src" ]; then
        warn "hypr-custom not found, skipping"
        return
    fi

    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        warn "Backing up hypr → hypr.bak"
        mv "$dst" "${dst}.bak"
    fi

    rm -rf "$dst"
    ln -sfn "$src" "$dst"
    success "hypr ${DIM}→ ~/.config/hypr-custom${RESET}"
}

# ── Link root-level rice assets
link_rice_assets() {
    local assets_dir="$RICE/assets"
    if [ ! -d "$assets_dir" ]; then
        return
    fi

    section "Linking rice assets"
    for file in "$assets_dir"/*; do
        [ -f "$file" ] || continue
        local name
        name=$(basename "$file")
        ln -sfn "$file" "$HOME/$name"
        success "${BOLD}$name${RESET} ${DIM}→ ~/$name${RESET}"
    done
}

# ── Link fish-sandbox config
link_fish_sandbox() {
    section "Linking fish-sandbox"

    local dst_dir="$HOME/.config/fish-sandbox/fish"
    mkdir -p "$dst_dir/conf.d"
    mkdir -p "$HOME/.config/fish-sandbox"

    cp "$CONFIG/fish-sandbox/ascii.txt" "$HOME/.config/fish-sandbox/ascii.txt"
    success "ascii.txt ${DIM}→ ~/.config/fish-sandbox/${RESET}"

    local src="$CONFIG/fish-sandbox/fish/config.fish"
    local dst="$dst_dir/config.fish"
    cp "$src" "$dst"
    success "fish-sandbox config.fish ${DIM}→ $dst${RESET}"

    ln -f "$CONFIG/fish/conf.d/notify_broker.fish" "$dst_dir/conf.d/notify_broker.fish"
    success "notify_broker.fish ${DIM}→ fish-sandbox/conf.d${RESET}"
}