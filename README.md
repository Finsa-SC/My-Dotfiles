# Dotfiles

![Desktop Overview](docs/screenshots/desktop-overview.png)

My personal Linux desktop environment and system configuration, built around **Hyprland**, **Quickshell**, and **Fish**.

This project started as a personal environment for penetration testing and everyday usage. Over time, its focus has shifted toward system administration, system monitoring, container-based experimentation, and general Linux productivity.

The configuration is designed to be modular, customizable, and reproducible through an installation script.

> **Current version:** 1.5.0
> **Platform:** Arch Linux  
> **Window manager:** Hyprland  
> **Desktop shell:** Quickshell  
> **License:** MIT

## Features

- Modular Lua-based Hyprland configuration.
- 2D workspace navigation with a configurable 5×5 grid.
- Custom Quickshell desktop interface.
- Dynamic environment session manager.
- Process management with one-shot and service modes.
- System monitoring dashboard.
- Media controls and audio visualization.
- Custom application launcher and notification interface.
- Fish shell enhancements and automatic Python virtual environment detection.
- Arch Linux and Debian container environments.
- Automated installation and uninstallation scripts.

## Repository Structure

```text
.
├── containers/
│   ├── Containerfile-arch
│   └── Containerfile-debian
├── my-rice/
│   └── .config/
│       ├── assets/
│       ├── fastfetch/
│       ├── fish/
│       ├── fish-sandbox/
│       ├── hypr-custom/
│       ├── kitty/
│       ├── nano/
│       ├── obs-studio/
│       ├── qs-lock/
│       ├── quickshell/
│       ├── scripts/
│       ├── sddm/
│       └── vim/
├── install.sh
├── uninstall.sh
├── packages.txt
├── version.toml
└── LICENSE
```

## Hyprland

The Hyprland configuration uses a modular Lua-based structure instead of keeping everything in a single configuration file.

### Configuration structure

```text
hypr-custom/
├── hyprland.lua
├── modules/
│   ├── animations.lua
│   ├── cursor.lua
│   ├── decoration.lua
│   ├── execs.lua
│   ├── general.lua
│   ├── input.lua
│   ├── keybinds.lua
│   ├── monitor.lua
│   ├── rules.lua
│   └── xwayland.lua
├── shaders/
│   └── dim.glsl
├── theme/
│   └── colors.lua
└── variables.lua
```

### 2D Workspace Navigation

Instead of a traditional one-dimensional workspace sequence, this configuration uses a **two-dimensional workspace grid**.

The default layout is 5 columns × 5 rows, allowing navigation in four directions:

- Left
- Right
- Up
- Down

The workspace grid and starting workspace are configurable through `variables.lua`.

```lua
_G.wsGrid  = { cols = 5, rows = 5 }
_G.wsStart = 13
```

Workspace navigation uses animated horizontal or vertical transitions depending on the movement direction.

### Centralized Variables

`variables.lua` contains shared configuration values, including:

- Default applications.
- Modifier key.
- Window gaps and borders.
- Rounding and opacity.
- Shadow and blur settings.
- Workspace navigation directions.
- Application shortcuts.
- Window management shortcuts.
- Hardware controls.
- Utility and sandbox shortcuts.

This makes it easier to customize the environment without searching through multiple configuration modules.

### Keybindings

The configuration includes shortcuts for:

| Action | Shortcut |
|---|---|
| Open terminal | `Super + Enter` |
| Open floating terminal | `Super + Alt + Enter` |
| Open browser | `Super + B` |
| Open second browser | `Super + Shift + B` |
| Open file manager | `Super + E` |
| Open editor | `Super + C` |
| Open second editor | `Super + Shift + C` |
| Open system monitor | `Ctrl + Shift + Esc` |
| Open note editor | `Super + N` |
| Open game center | `Super + G` |
| Close window | `Super + Q` |
| Toggle floating | `Super + Space` |
| Fullscreen | `Super + F` |
| Toggle special workspace | `Super + S` |
| Application drawer | `Super + D` |
| Change wallpaper | `Super + W` |
| Clipboard history | `Super + V` |
| Lock screen | `Super + L` |
| Power Panel | `Super + P` |
| Screenshot | `Super + Shift + S` |
| Save screenshot | `Super + Ctrl + S` |
| Color picker | `Super + Shift + P` |
| OCR text extraction | `Super + Shift + T` |
| Debian sandbox | `Super + Shift + Enter` |
| Arch sandbox | `Super + T` |

Additional shortcuts cover directional window focus, window movement, resizing, volume, brightness, and workspace management.

### Read-Only Mode

A keyboard lockdown mode is implemented using a Hyprland submap.

When enabled, normal keyboard input is blocked while window navigation and workspace navigation remain available. A dedicated shortcut releases the keyboard again.

## Quickshell

Quickshell is the main interface layer of this desktop environment. It provides a collection of interactive panels, controls, visual indicators, and system utilities.

### Feature Control

![Feature Controll](docs/screenshots/feature-control.png)

The Feature Control panel allows individual Quickshell components to be enabled or disabled.

Available feature switches include:

- Cockpit
- Notifications
- App Drawer
- Process Panel
- Environment
- Expand Panel
- Splash Screen
- Process Trigger Effects

This allows the user to keep only the components they need active.

### Environment Manager

![Environtment Manager](docs/screenshots/environment-manager.png)

The Environment Panel provides session-based environment variable management.

Features:

- Create named environment sessions.
- Add multiple environment variables and values.
- Apply a session to terminals spawned afterward.
- Save sessions for later use.
- Load previously saved sessions.

The goal is to make environment management easier without manually exporting variables every time a new terminal is opened.

### Process Manager

![Process Manager](docs/screenshots/process-panel.png)

The top-center Process Trigger has two display modes:

**Enabled mode**
- CAVA audio visualization.
- Microphone activity detection.
- Recording activity detection.
- Download activity detection.

**Disabled mode**
- Displays a minimal Process label.

Holding and dragging the trigger downward opens the Process Panel.

The Process Panel supports:

- One-shot process execution.
- Persistent service or loop execution.
- Custom process definitions.

Custom process scripts can be placed in:

```text
~/.config/quickshell/processes.d/
```

### Media and Hardware Controls

![Media Controll](docs/screenshots/media-control.png)

The right-side dock reveals volume and brightness controls when the pointer approaches it.

The Expand Panel can be opened by holding and dragging its trigger toward the left.

It provides:

- Current media information.
- Album artwork.
- CAVA visualization.
- Previous, pause, and next controls.
- Audio equalizer with adjustable frequency bands.

### System Monitoring Dashboard

![System Monitoring Dashboard](docs/screenshots/cockpit-dashboard.png)

The bottom dock contains an interactive system monitoring dashboard.

It can be opened by dragging its trigger upward.

The dashboard supports configurable monitoring intervals and provides information about:

- CPU usage.
- GPU usage.
- Memory usage.
- Disk usage.
- Disk I/O.
- Network I/O.
- Swap usage.
- Network connection status.
- Temperature and other system metrics.

### Application Drawer

![Application Drawer](docs/screenshots/app-drawer.png)

The application drawer can be opened using:

```text
Super + D
```

It displays installed applications and includes a search feature for quickly finding applications.

### Notifications and Splash Screen

The shell includes a custom notification card interface and a startup splash screen.

### Power Menu

![Power Menu](docs/screenshots/power.png)

The power panel can be opened using:

```text
Super + D
```
The power menu provides controls for:

- Sleep.
- Power off.
- Logout.
- Lock.
- Hibernate.
- Reboot.
- Notification history

## Fish Shell

The Fish configuration focuses on interactive terminal productivity and workflow improvements.

### Automatic Python Virtual Environment

Fish automatically searches the current directory and its parent directories for Python virtual environments.

Supported directory names:

```text
.venv/
venv/
env/
```

When a matching environment is found, it is activated automatically.

When moving to another project, the previous environment is deactivated and the new one is activated.

### Interactive Shell Enhancements

- Fastfetch runs when an interactive shell starts.
- Direnv integration.
- Zoxide integration using `cd`.
- Eza-powered `ls` command.
- Custom Git abbreviations.
- Custom prompt with execution time and exit status.

### Custom Prompt

The Fish prompt displays:

- Current directory.
- Git branch.
- Added and deleted line counts.
- Git commits ahead of or behind the upstream branch.
- Command execution duration.
- Command exit status.
- Active Python virtual environment.
- Terminal lockdown status.

### Terminal Lockdown

A custom terminal command lock is available through:

```fish
lock
```

It prevents normal command execution while locked.

To restore command execution:

```fish
delock
```

### Environment Utilities

The configuration also includes:

```fish
env-export
```

This function reads `.env` entries and exports their variables into the current shell.

Other utilities include Git abbreviations, terminal browsing through `w3m`, and custom aliases for common commands.

## Container Environments

The project includes container definitions for Arch Linux and Debian.

These environments are built automatically by the installer when Podman is available.

### Available Images

| Environment | Local image name | Purpose |
|---|---|---|
| Arch Linux | `localhost/arch-fish` | Testing a clean Arch environment |
| Debian | `localhost/debian-fish` | Server simulation, package testing, and experimentation |

The Arch container also includes `uv` copied from the official Astral `uv` image.

The containers provide isolated environments for experimentation without requiring changes to the host system.

## Installation

**Target platform:** Arch Linux.

The current installer uses Pacman for system package installation and supports AUR packages through an available AUR helper.

Clone the repository:

```bash
git clone https://github.com/Finsa-SC/dotfiles.git
cd dotfiles
```

Install the complete environment:

```bash
./install.sh all
```

The installer handles tasks such as:

- Installing packages.
- Creating common user directories.
- Copying wallpapers.
- Configuring Fastfetch.
- Setting up SDDM.
- Configuring selected sudo permissions.
- Preparing container images.
- Creating configuration symlinks.
- Setting up Fish sandbox configuration.
- Configuring Nano and Vim.

### Selective Installation

The installer also supports individual operations:

```bash
./install.sh packages
./install.sh links
./install.sh dirs
./install.sh fastfetch
./install.sh sddm
./install.sh nano
./install.sh vim
./install.sh yay
./install.sh sandbox
```

Check the installer source for the latest supported targets and their behavior.

### Package Configuration

Packages are defined in:

```text
packages.txt
```

The installer recognizes these package types:

| Prefix | Description |
|---|---|
| `pacman` | Install through Pacman |
| `aur` | Install through an AUR helper |
| `optional` | Ask before attempting installation |

Review `packages.txt` before installation and adjust the package selection to match your system.

## Uninstallation

The repository includes an uninstaller:

```bash
./uninstall.sh
```

Review `uninstall.sh` before executing it so you understand which configurations and files it changes or removes.

## Customization

Most configuration files are stored under:

```text
my-rice/.config/
```

Some useful locations:

| Path | Purpose |
|---|---|
| `hypr-custom/variables.lua` | Hyprland applications, shortcuts, and appearance variables |
| `hypr-custom/modules/` | Individual Hyprland modules |
| `quickshell/theme/` | Quickshell theme configuration |
| `quickshell/local/` | Local Quickshell configuration |
| `quickshell/processes.d/` | Custom process scripts |
| `fish/config.fish` | Interactive Fish configuration |
| `scripts/` | Utility and sandbox scripts |
| `fish-sandbox/` | Fish configuration for the sandbox terminal |
| `containers/` | Container build definitions |

## Project Status

This project is currently at version **1.5.0**.

The main desktop environment and its core features are considered complete for the current stage. Future changes will focus on maintenance, refinements, improvements, and additional functionality when needed.

The project is primarily designed for Arch Linux with Hyprland. Other distributions may require manual adjustments, especially for package installation and system-specific configuration.

## License

This project is licensed under the MIT License.

Copyright (c) 2026 Finsa Kusuma Putra (Finsa-SC).

See [LICENSE](LICENSE) for the full license text.

---

**Built for a customizable Linux workflow.**
