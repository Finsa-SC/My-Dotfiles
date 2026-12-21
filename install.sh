#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MOD_DIR="$SCRIPT_DIR/scripts"

source "$MOD_DIR/common.sh"
source "$MOD_DIR/packages.sh"
source "$MOD_DIR/links.sh"
source "$MOD_DIR/system.sh"

info "Dotfiles : ${BOLD}$DOTFILES${RESET}"
info "Home     : ${BOLD}$HOME${RESET}"

run_links() {
    link_configs
    link_hypr
    link_assets
    link_rice_assets
    link_fish_sandbox
}

run_system() {
    setup_sddm
    setup_pentest
    setup_sandbox_image
    setup_sudoers
    setup_cursor
    setup_qs_lock
    setup_hyprexpo
}

case "${1:-all}" in
    packages)  install_packages ;;
    links)     run_links ;;
    dirs)      init_dirs; move_wallpapers ;;
    sandbox)   setup_sandbox_image ;;
    fastfetch) setup_fastfetch ;;
    sddm)      setup_sddm ;;
    nano)      setup_nano ;;
    vim)       setup_vim ;;
    yay)       install_yay ;;
    all)
        install_packages
        init_dirs
        move_wallpapers
        setup_fastfetch
        run_system
        setup_nano
        setup_vim
        run_links
        ;;
    *)
        echo -e "Usage: ${BOLD}$0${RESET} [all|packages|links|dirs|sandbox|fastfetch|sddm|nano|vim|yay]"
        exit 1
        ;;
esac

echo ""
success "${BOLD}Installation complete!${RESET}"