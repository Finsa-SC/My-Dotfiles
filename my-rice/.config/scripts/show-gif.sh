#!/bin/bash

# show-gif - Floating GIF viewer manager for quickshell
# Usage:
#   show-gif <path/to/gif>           # Add GIF (default: center screen, 300x300)
#   show-gif <path> -s/--size WxH    # Specify size (e.g., 400x300)
#   show-gif <path> -p/--pos X,Y     # Specify position (e.g., 100,200)
#   show-gif <path> -r/--remove      # Remove GIF
#   show-gif -h/--help               # Show help

set -e

# Config paths
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"
GIF_CONFIG="$CACHE_DIR/gifs.json"
QUICKSHELL_BIN="quickshell"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Initialize config if it doesn't exist
init_config() {
    mkdir -p "$CACHE_DIR"
    if [[ ! -f "$GIF_CONFIG" ]]; then
        echo '{"gifs": []}' > "$GIF_CONFIG"
    fi
}

# Get next available GIF ID
get_next_id() {
    local max_id=$(jq -r '.gifs[].id | tonumber' "$GIF_CONFIG" 2>/dev/null | sort -n | tail -1 || echo 0)
    echo $((max_id + 1))
}

# Get screen resolution
get_screen_size() {
    # Try to get from Wayland/X11
    if command -v wlr-randr &> /dev/null; then
        wlr-randr | grep -oP '\d+x\d+' | head -1
    elif command -v xrandr &> /dev/null; then
        xrandr | grep -oP '\d+x\d+' | head -1
    else
        echo "1920x1080" # fallback
    fi
}

# Calculate center position
center_position() {
    local screen_size=$(get_screen_size)
    local screen_w="${screen_size%x*}"
    local screen_h="${screen_size#*x}"
    local width=$1
    local height=$2
    
    local x=$(( (screen_w - width) / 2 ))
    local y=$(( (screen_h - height) / 2 ))
    
    echo "$x,$y"
}

# Generate unique ID for GIF
generate_id() {
    echo "gif-$(date +%s)-$(shuf -i 1000-9999 -n 1)"
}

# Add GIF to config
add_gif() {
    local path="$1"
    local width="$2"
    local height="$3"
    local x="$4"
    local y="$5"
    
    # Validate file exists
    if [[ ! -f "$path" ]]; then
        echo -e "${RED}Error: File not found: $path${NC}" >&2
        exit 1
    fi
    
    # Get absolute path
    local abs_path=$(cd "$(dirname "$path")" && pwd)/$(basename "$path")
    
    # Generate ID and create entry
    local id=$(generate_id)
    
    # Add to JSON
    jq --arg id "$id" \
       --arg path "$abs_path" \
       --argjson width "$width" \
       --argjson height "$height" \
       --argjson x "$x" \
       --argjson y "$y" \
       '.gifs += [{id: $id, path: $path, width: $width, height: $height, x: $x, y: $y}]' \
       "$GIF_CONFIG" > "${GIF_CONFIG}.tmp" && mv "${GIF_CONFIG}.tmp" "$GIF_CONFIG"
    
    echo -e "${GREEN}✓ GIF added${NC}"
    echo -e "  ${BLUE}Path:${NC} $abs_path"
    echo -e "  ${BLUE}Size:${NC} ${width}x${height}"
    echo -e "  ${BLUE}Position:${NC} $x, $y"
    echo -e "  ${BLUE}ID:${NC} $id"
}

# Remove GIF from config
remove_gif() {
    local path="$1"
    
    # Get absolute path
    local abs_path=$(cd "$(dirname "$path")" 2>/dev/null && pwd)/$(basename "$path") || return 1
    
    # Check if exists
    local count=$(jq "[.gifs[] | select(.path == \"$abs_path\")] | length" "$GIF_CONFIG")
    
    if [[ $count -eq 0 ]]; then
        echo -e "${YELLOW}Warning: GIF not found in config: $path${NC}" >&2
        return 1
    fi
    
    # Remove from JSON
    jq "del(.gifs[] | select(.path == \"$abs_path\"))" "$GIF_CONFIG" > "${GIF_CONFIG}.tmp" && \
    mv "${GIF_CONFIG}.tmp" "$GIF_CONFIG"
    
    echo -e "${GREEN}✓ GIF removed${NC}"
}

# Show help
show_help() {
    cat << 'EOF'
show-gif - Floating GIF viewer for quickshell

USAGE:
    show-gif <path/to/gif>              Add GIF (default: 300x300, centered)
    show-gif <path> [-s/--size WxH]     Set size (e.g., 400x300)
    show-gif <path> [-p/--pos X,Y]      Set position (e.g., 100,200)
    show-gif <path> [-r/--remove]       Remove GIF
    show-gif [-h/--help]                Show this help

EXAMPLES:
    # Add GIF with default settings
    show-gif ~/Pictures/animation.gif

    # Add GIF with custom size
    show-gif ~/Pictures/animation.gif --size 400x300

    # Add GIF with size and position
    show-gif ~/Pictures/animation.gif -s 400x300 -p 100,200

    # Remove GIF
    show-gif ~/Pictures/animation.gif --remove

NOTES:
    - GIFs are stored in RAM, reload after reboot
    - Use Esc key to close individual GIFs
    - Drag GIF to move, drag edges/corners to resize
    - Positions and sizes persist in ~/.cache/quickshell/gifs.json

EOF
}

# Parse arguments
main() {
    init_config
    
    # Check if no arguments
    if [[ $# -eq 0 ]]; then
        show_help
        exit 0
    fi
    
    # Check for help flag first
    for arg in "$@"; do
        if [[ "$arg" == "-h" || "$arg" == "--help" ]]; then
            show_help
            exit 0
        fi
    done
    
    local gif_path="$1"
    shift || true
    
    local width=300
    local height=300
    local pos=""
    local remove_mode=false
    
    # Parse flags
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -s|--size)
                if [[ ! "$2" =~ ^[0-9]+x[0-9]+$ ]]; then
                    echo -e "${RED}Error: Invalid size format. Use WxH (e.g., 400x300)${NC}" >&2
                    exit 1
                fi
                width="${2%x*}"
                height="${2#*x}"
                shift 2
                ;;
            -p|--pos)
                if [[ ! "$2" =~ ^[0-9]+,[0-9]+$ ]]; then
                    echo -e "${RED}Error: Invalid position format. Use X,Y (e.g., 100,200)${NC}" >&2
                    exit 1
                fi
                pos="$2"
                shift 2
                ;;
            -r|--remove)
                remove_mode=true
                shift
                ;;
            *)
                echo -e "${RED}Error: Unknown flag: $1${NC}" >&2
                show_help
                exit 1
                ;;
        esac
    done
    
    # Handle remove mode
    if [[ "$remove_mode" == true ]]; then
        remove_gif "$gif_path"
        exit $?
    fi
    
    # Default to centered position if not specified
    if [[ -z "$pos" ]]; then
        pos=$(center_position "$width" "$height")
    fi
    
    local x="${pos%,*}"
    local y="${pos#*,}"
    
    # Add GIF
    add_gif "$gif_path" "$width" "$height" "$x" "$y"
}

main "$@"

