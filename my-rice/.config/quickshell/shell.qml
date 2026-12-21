import Quickshell
import Quickshell.Io
import QtQuick
import "./components"
import "components/annotation"
import "./theme" as Theme

ShellRoot {
    id: root

    IpcHandler {
        target: "expo"

        function setMode(enabled: bool): void {
            Theme.State.expoMode = enabled
            console.log("[EXPO IPC] setMode:", enabled)
        }

        function toggle(): void {
            Theme.State.expoMode = !Theme.State.expoMode
            console.log("[EXPO IPC] toggle:", Theme.State.expoMode)
        }
    }

    // ─────────────────────────────────────
    // Feature states
    // ─────────────────────────────────────

    property bool configLoaded: false

    property bool cockpitEnabled: true
    property bool notificationsEnabled: true
    property bool drawerEnabled: true
    property bool processEnabled: true
    property bool environmentEnabled: true
    property bool expandEnabled: true
    property bool splashEnabled: true
    property bool processTriggerEffectsEnabled: true
    property bool animationEnabled: true
    property bool panelExpanded: false

    // ─────────────────────────────────────
    // Load configuration
    // ─────────────────────────────────────

    Process {
        id: loadFeatures

        command: ["bash", "-c", `
            CONFIG="$HOME/.config/quickshell/local/features.conf"

            if [ -f "$CONFIG" ]; then
                cat "$CONFIG"
            else
                printf '%s\\n' \
                    'cockpit=true' \
                    'notifications=true' \
                    'drawer=true' \
                    'process=true' \
                    'environment=true' \
                    'expand=true' \
                    'splash=true' \
                    'processTriggerEffects=true' \
                    'animation=true'
            fi

            echo '__CONFIG_LOADED__'
        `]

        running: true

        stdout: SplitParser {
            onRead: data => {
                let line = data.trim()

                if (line === "__CONFIG_LOADED__") {
                    root.configLoaded = true
                    return
                }

                let parts = line.split("=")
                if (parts.length !== 2) return

                let key = parts[0]
                let value = parts[1] === "true"

                switch (key) {
                    case "cockpit":
                        root.cockpitEnabled = value
                        break

                    case "notifications":
                        root.notificationsEnabled = value
                        break

                    case "drawer":
                        root.drawerEnabled = value
                        break

                    case "process":
                        root.processEnabled = value
                        break

                    case "environment":
                        root.environmentEnabled = value
                        break

                    case "expand":
                        root.expandEnabled = value
                        break

                    case "splash":
                        root.splashEnabled = value
                        break

                    case "processTriggerEffects":
                        root.processTriggerEffectsEnabled = value
                        break

                    case "animation":
                        root.animationEnabled = value
                        break
                }
            }
        }
    }

    // ─────────────────────────────────────
    // Save configuration
    // ─────────────────────────────────────

    Process {
        id: saveFeatures

        command: [
            "bash", "-c", `
                mkdir -p "$HOME/.config/quickshell/local"

                printf '%s\\n' \
                    "cockpit=$1" \
                    "notifications=$2" \
                    "drawer=$3" \
                    "process=$4" \
                    "environment=$5" \
                    "expand=$6" \
                    "splash=$7" \
                    "processTriggerEffects=$8" \
                    "animation=$9" \
                    > "$HOME/.config/quickshell/local/features.conf"
            `,
            "bash",
            root.cockpitEnabled ? "true" : "false",
            root.notificationsEnabled ? "true" : "false",
            root.drawerEnabled ? "true" : "false",
            root.processEnabled ? "true" : "false",
            root.environmentEnabled ? "true" : "false",
            root.expandEnabled ? "true" : "false",
            root.splashEnabled ? "true" : "false",
            root.processTriggerEffectsEnabled ? "true" : "false",
            root.animationEnabled ? "true" : "false"
        ]

        running: false
    }

    // ─────────────────────────────────────
    // Update feature state
    // ─────────────────────────────────────

    function setFeature(name: string, enabled: bool): void {
        switch (name) {
            case "cockpit":
                root.cockpitEnabled = enabled
                break

            case "notifications":
                root.notificationsEnabled = enabled
                break

            case "drawer":
                root.drawerEnabled = enabled
                if (!enabled && drawerLoader.item && drawerLoader.item.isOpen)
                    drawerLoader.item.close()
                break

            case "process":
                root.processEnabled = enabled
                if (!enabled && processPanelLoader.item && processPanelLoader.item._open)
                    processPanelLoader.item.close()
                break

            case "environment":
                root.environmentEnabled = enabled
                if (!enabled && environmentLoader.item && environmentLoader.item._open)
                    environmentLoader.item.close()
                break

            case "expand":
                root.expandEnabled = enabled
                if (!enabled) {
                    root.panelExpanded = false
                    sliderPanel.isHovered = false
                    hoverResetTimer.stop()
                    if (expandLoader.item)
                        expandLoader.item.isExpanded = false
                }
                break

            case "splash":
                root.splashEnabled = enabled
                break

            case "processTriggerEffects":
                root.processTriggerEffectsEnabled = enabled
                break

            case "animation":
                root.animationEnabled = enabled
                break

            default:
                return
        }

        // Debounce writes so rapid toggles are saved together.
        saveFeaturesTimer.restart()
    }

    Timer {
        id: saveFeaturesTimer
        interval: 150
        repeat: false
        onTriggered: {
            saveFeatures.running = false
            saveFeatures.running = true
        }
    }

    IpcHandler {
        target: "features"

        function set(name: string, enabled: bool): void {
            root.setFeature(name, enabled)
        }
    }

    // ─────────────────────────────────────
    // Splash screen
    // ─────────────────────────────────────

    Loader {
        active: root.configLoaded && root.splashEnabled

        sourceComponent: Component {
            SplashScreen {}
        }
    }

    // ─────────────────────────────────────
    // Sidebar
    // ─────────────────────────────────────

    SideBar {
        configLoaded: root.configLoaded
        featureStates: ({
            cockpit: root.cockpitEnabled,
            notifications: root.notificationsEnabled,
            drawer: root.drawerEnabled,
            process: root.processEnabled,
            environment: root.environmentEnabled,
            expand: root.expandEnabled,
            splash: root.splashEnabled,
            processTriggerEffects: root.processTriggerEffectsEnabled,
            animation: root.animationEnabled
        })

        onFeatureToggled: (key, enabled) => {
            root.setFeature(key, enabled)
        }
    }

    // ─────────────────────────────────────
    // Wallpaper picker
    // ─────────────────────────────────────

    WallpaperPicker {
        id: wallpaperPicker
    }

    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            if (wallpaperPicker.visible)
                wallpaperPicker.close()
            else
                wallpaperPicker.open()
        }
    }

    // ─────────────────────────────────────
    // Slider panel
    // ─────────────────────────────────────

    SliderPanel {
        id: sliderPanel

        panelExpanded: root.panelExpanded
        expandEnabled: root.expandEnabled
        simple: !root.animationEnabled

        onExpandRequested: {
            root.panelExpanded = true

            if (expandLoader.item)
                expandLoader.item.isExpanded = true
        }

        onCollapseRequested: {
            root.panelExpanded = false

            if (expandLoader.item)
                expandLoader.item.isExpanded = false
        }
    }

    HoverZone {
        onTriggered: {
            sliderPanel.isHovered = true
            hoverResetTimer.restart()
        }
    }

    Timer {
        id: hoverResetTimer

        interval: 2000
        repeat: false

        onTriggered: sliderPanel.isHovered = false
    }

    // ─────────────────────────────────────
    // Expand panel
    // ─────────────────────────────────────

    Loader {
        id: expandLoader

        active: root.configLoaded && root.expandEnabled

        sourceComponent: Component {
            ExpandPanel {
                id: expandPanel
            }
        }
    }

    // ─────────────────────────────────────
    // App drawer
    // ─────────────────────────────────────

    Loader {
        id: drawerLoader

        active: root.configLoaded && root.drawerEnabled

        sourceComponent: Component {
            AppDrawer {
                id: drawer
            }
        }
    }

    IpcHandler {
        target: "drawer"

        function toggle(): void {
            if (!root.drawerEnabled) return
            if (!drawerLoader.item) return

            if (drawerLoader.item.isOpen)
                drawerLoader.item.close()
            else
                drawerLoader.item.open()
        }
    }

    // ─────────────────────────────────────
    // Notifications
    // ─────────────────────────────────────

    Loader {
        active: root.configLoaded && root.notificationsEnabled

        sourceComponent: Component {
            NotificationPopup {}
        }
    }

    // ─────────────────────────────────────
    // Cockpit dashboard
    // ─────────────────────────────────────

    Loader {
        id: cockpitLoader
        active: root.configLoaded && root.cockpitEnabled

        sourceComponent: Item {
            id: cockpitGroup
            property alias dash: cockpitDash

            CockpitDash {
                id: cockpitDash
            }

            CockpitTrigger {
                dashOpen: cockpitDash._open
                dashOffset: cockpitDash._open
                    ? cockpitDash.panelHeight + cockpitDash.tabHeight
                    : 0
                onOpenRequested: cockpitDash.open()
                onCloseRequested: cockpitDash.close()
            }
        }
    }

    // ─────────────────────────────────────
    // Utilities panel
    // ─────────────────────────────────────

    Loader {
        id: utilitiesLoader

        active: root.configLoaded

        sourceComponent: Component {
            UtilitiesPanel {}
        }
    }

    IpcHandler {
        target: "utilities"

        function toggle(): void {
            if (!utilitiesLoader.item) return

            if (utilitiesLoader.item._open)
                utilitiesLoader.item.close()
            else
                utilitiesLoader.item.open()
        }
    }

    // ─────────────────────────────────────
    // Clipboard history
    // ─────────────────────────────────────

    ClipboardHistory {
        id: clipboard
    }

    IpcHandler {
        target: "clipboard"

        function toggle(): void {
            if (clipboard.visible)
                clipboard.close()
            else
                clipboard.open()
        }
    }

    // ─────────────────────────────────────
    // Process panel
    // ─────────────────────────────────────

    Loader {
        id: processPanelLoader

        active: root.configLoaded && root.processEnabled

        sourceComponent: Component {
            ProcessPanel {
                id: processPanel
            }
        }
    }

    ProcessTrigger {
        visible: root.configLoaded && root.processEnabled

        effectsEnabled: root.processTriggerEffectsEnabled

        dashOpen: processPanelLoader.item
            ? processPanelLoader.item._open
            : false

        dashOffset: processPanelLoader.item
            && processPanelLoader.item._open
            ? processPanelLoader.item.panelHeight
            : 0

        onOpenRequested: {
            if (processPanelLoader.item)
                processPanelLoader.item.open()
        }

        onCloseRequested: {
            if (processPanelLoader.item)
                processPanelLoader.item.close()
        }
    }

    IpcHandler {
        target: "processes"

        function toggle(): void {
            if (!root.processEnabled) return
            if (!processPanelLoader.item) return

            if (processPanelLoader.item._open)
                processPanelLoader.item.close()
            else
                processPanelLoader.item.open()
        }
    }

    // ─────────────────────────────────────
    // Environment panel
    // ─────────────────────────────────────

    Loader {
        id: environmentLoader

        active: root.configLoaded && root.environmentEnabled

        sourceComponent: Component {
            EnvironmentPanel {}
        }
    }

    IpcHandler {
        target: "environment"

        function toggle(): void {
            if (!root.environmentEnabled) return
            if (!environmentLoader.item) return

            if (environmentLoader.item._open)
                environmentLoader.item.close()
            else
                environmentLoader.item.open()
        }
    }

    // ─────────────────────────────────────
    // Screen annotation
    // ─────────────────────────────────────

    Annotation {
        id: annotation
    }

    IpcHandler {
        target: "annotation"

        function toggle(): void {
            if (annotation.visible) {
                annotation.closeAnnotation()
            } else {
                annotation.visible = true
            }
        }
    }


    // ─────────────────────────────────────
    // Workspace overview
    // ─────────────────────────────────────

    Loader {
        id: workspaceOverviewLoader

        active: root.configLoaded

        sourceComponent: Component {
            WorkspaceOverview {
                id: workspaceOverview
            }
        }
    }

    IpcHandler {
        target: "workspaceOverview"

        function toggle(): void {
            if (!workspaceOverviewLoader.item) return
            workspaceOverviewLoader.item.toggle()
        }
    }
}
