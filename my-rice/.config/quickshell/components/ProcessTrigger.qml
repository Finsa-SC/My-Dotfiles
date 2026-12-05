
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

PanelWindow {
    id: triggerZone

    anchors { top: true }
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayershell.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    implicitWidth: visualizer.width + 20
    implicitHeight: visible ? 48 : 0

    property bool dashOpen: false
    property int dashOffset: 0

    margins.left: (Quickshell.screens[0].width - implicitWidth) / 2
    margins.top: dashOffset

    Behavior on margins.top {
        NumberAnimation {
            duration: 300
            easing.type: Easing.OutCubic
        }
    }

    signal openRequested()
    signal closeRequested()

    property bool effectsEnabled: true

    property bool isHovered: false
    property bool isDragging: false
    property real dragStartY: 0
    readonly property int dragThreshold: 40

    // Activity states
    property bool recording: false
    property bool recordingPaused: false
    property string recordingTime: "00:00:00"
    property bool downloading: false
    property bool microphoneInUse: false

    readonly property int activeIndicators:
        (microphoneInUse ? 1 : 0) +
        (recording ? 1 : 0) +
        (downloading ? 1 : 0)

    // OBS recording state: true|HH:MM:SS|paused
    FileView {
        id: recordingState

        path: Quickshell.env("HOME") +
            "/.local/state/quickshell/recording"

        watchChanges: true

        function applyState() {
            const value = text().trim()

            // Backward compatibility with the old true/false file format.
            if (value === "true" || value === "false") {
                triggerZone.recording = value === "true"
                triggerZone.recordingPaused = false
                if (!triggerZone.recording)
                    triggerZone.recordingTime = "00:00:00"
                return
            }

            const fields = value.split("|")
            if (fields.length < 3)
                return

            triggerZone.recording = fields[0] === "true"
            triggerZone.recordingTime = fields[1] || "00:00:00"
            triggerZone.recordingPaused = fields[2] === "true"

            if (!triggerZone.recording) {
                triggerZone.recordingPaused = false
                triggerZone.recordingTime = "00:00:00"
            }
        }

        onLoaded: applyState()
        onFileChanged: reload()

        onLoadFailed: error => {
            console.warn("[OBS] Unable to read recording state:", error)
        }
    }

    // Fallback polling also handles the file being created after Quickshell starts.
    Timer {
        interval: 500
        running: true
        repeat: true

        onTriggered: recordingState.reload()
    }

    Process {
        id: downloadMonitor

        command: [
            "bash",
            "-c",
            `
            DOWNLOAD_DIR="$(xdg-user-dir DOWNLOAD 2>/dev/null)"
            [ -n "$DOWNLOAD_DIR" ] || DOWNLOAD_DIR="$HOME/Downloads"

            while true; do
                ACTIVE=false

                for proc in curl wget pacman paru yay aria2c axel yt-dlp; do
                    if pgrep -x "$proc" >/dev/null 2>&1; then
                        ACTIVE=true
                        break
                    fi
                done

                if [ "$ACTIVE" = false ] && [ -d "$DOWNLOAD_DIR" ]; then
                    if find "$DOWNLOAD_DIR" -maxdepth 1 -type f \
                        \\( -name '*.part' \
                        -o -name '*.crdownload' \
                        -o -name '*.download' \\) \
                        -print -quit | grep -q .; then
                        ACTIVE=true
                    fi
                fi

                echo "$ACTIVE"
                sleep 1
            done
            `
        ]

        running: true

        stdout: SplitParser {
            splitMarker: "\n"

            onRead: data => {
                console.log("[DownloadMonitor] stdout:", JSON.stringify(data))

                triggerZone.downloading = data.trim() === "true"
                console.log("[DownloadMonitor] downloading:", triggerZone.downloading)
            }
        }

        stderr: SplitParser {
            splitMarker: "\n"

            onRead: data => {
                console.log("[DownloadMonitor] stderr:", data)
            }
        }
    }

    // CAVA data
    property real cavaPeak: 0

    Process {
        id: cavaProcess

        command: [
            "cava",
            "-p",
            Quickshell.shellDir + "/cava.conf"
        ]

        running: triggerZone.effectsEnabled

        stdout: SplitParser {
            splitMarker: "\n"

            onRead: data => {
                if (!triggerZone.effectsEnabled)
                    return

                const samples = data.split(";")
                    .map(value => Number(value))
                    .filter(value => Number.isFinite(value))

                if (samples.length >= 5) {
                    const peak = Math.max(...samples.slice(0, 5))

                    triggerZone.cavaPeak = Math.min(
                        peak / 100,
                        1
                    )
                }
            }
        }
    }

    // Microphone activity
    Process {
        id: micUsageCheck

        command: [
            "bash",
            "-c",
            `pactl list source-outputs |
             awk '
                /^Source Output #/ { stream = 1 }
                /application.process.binary = "cava"/ { stream = 0 }
                /application.process.binary = / && stream == 1 { found = 1 }
                END { print (found ? "true" : "false") }
             '`
        ]

        running: false

        stdout: SplitParser {
            onRead: data => {
                triggerZone.microphoneInUse = data.trim() === "true"
            }
        }
    }

    Timer {
        interval: 1000
        running: triggerZone.effectsEnabled
        repeat: true

        onTriggered: {
            if (!micUsageCheck.running)
                micUsageCheck.running = true
        }
    }

    Component.onCompleted: {
        if (triggerZone.effectsEnabled)
            micUsageCheck.running = true
    }

    onEffectsEnabledChanged: {
        if (!effectsEnabled) {
            microphoneInUse = false
            micUsageCheck.running = false
        }
    }

    HoverHandler {
        onHoveredChanged: triggerZone.isHovered = hovered
    }

    MouseArea {
        anchors.fill: parent
        preventStealing: true

        property bool dragged: false

        onPressed: mouse => {
            dragged = false

            if (!triggerZone.effectsEnabled)
                return

            triggerZone.isDragging = true
            triggerZone.dragStartY = mouse.y
        }

        onPositionChanged: mouse => {
            if (!triggerZone.effectsEnabled || !triggerZone.isDragging)
                return

            if (!triggerZone.dashOpen) {
                const deltaDown = mouse.y - triggerZone.dragStartY

                dragIndicator.dragProgress = Math.max(
                    0,
                    Math.min(deltaDown / triggerZone.dragThreshold, 1)
                )
            } else {
                const deltaUp = triggerZone.dragStartY - mouse.y

                dragIndicator.dragProgress = Math.max(
                    0,
                    Math.min(deltaUp / triggerZone.dragThreshold, 1)
                ) * -1
            }
        }

        onReleased: mouse => {
            if (triggerZone.effectsEnabled) {
                if (!triggerZone.dashOpen) {
                    const deltaDown = mouse.y - triggerZone.dragStartY

                    if (deltaDown >= triggerZone.dragThreshold)
                        triggerZone.openRequested()
                } else {
                    const deltaUp = triggerZone.dragStartY - mouse.y

                    if (deltaUp >= triggerZone.dragThreshold)
                        triggerZone.closeRequested()
                }

                dragIndicator.dragProgress = 0
                triggerZone.isDragging = false
            } else {
                if (!triggerZone.dashOpen)
                    triggerZone.openRequested()
                else
                    triggerZone.closeRequested()
            }
        }

        onCanceled: {
            dragIndicator.dragProgress = 0
            triggerZone.isDragging = false
        }
    }

    // Visualizer container
    Rectangle {
        id: visualizer

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 4

        visible: true

        width: 90 +
            (triggerZone.microphoneInUse ? 24 : 0) +
            (triggerZone.downloading ? 24 : 0) +
            (triggerZone.recording ? 76 : 0)
        height: 28
        radius: 14

        Behavior on width {
            NumberAnimation {
                duration: 300
                easing.type: Easing.OutCubic
            }
        }

        color: triggerZone.effectsEnabled
            ? (triggerZone.isHovered || triggerZone.isDragging
                ? "#363a4f"
                : "#24273a")
            : "#24273a"

        border.color: triggerZone.effectsEnabled && dragIndicator.dragProgress !== 0
            ? "#c6a0f6"
            : "#363a4f"

        border.width: 1

        // Effects
        Loader {
            id: effectsLoader

            anchors.fill: parent
            active: triggerZone.effectsEnabled

            sourceComponent: Component {
                Item {
                    id: effectsContent

                    Row {
                        id: contentRow

                        anchors.centerIn: parent
                        spacing: 8

                        // CAVA group
                        Row {
                            id: cavaBars

                            spacing: 4

                            anchors.verticalCenter: parent.verticalCenter

                            Repeater {
                                model: 5

                                Rectangle {
                                    required property int index

                                    readonly property real weight: [
                                        0.35, 0.65, 1.0, 0.65, 0.35
                                    ][index]

                                    width: 3

                                    height: Math.max(
                                        2,
                                        triggerZone.cavaPeak * 22 * weight
                                    )

                                    radius: 2
                                    color: "#696BDD"

                                    anchors.verticalCenter: parent.verticalCenter

                                    Behavior on height {
                                        NumberAnimation {
                                            duration: 80
                                            easing.type: Easing.OutQuad
                                        }
                                    }
                                }
                            }
                        }

                        // Indicators group
                        Row {
                            id: indicatorRow

                            anchors.verticalCenter: parent.verticalCenter

                            spacing: 7

                            Image {
                                anchors.verticalCenter: parent.verticalCenter

                                visible: triggerZone.microphoneInUse

                                source: "file://" +
                                    Quickshell.shellDir +
                                    "/../assets/michropone.png"

                                width: visible ? 14 : 0
                                height: 14

                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter

                                visible: triggerZone.downloading

                                text: "󰇚"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15

                                color: "#a6ff00"
                            }

                            Rectangle {
                                id: recordingDot

                                anchors.verticalCenter: parent.verticalCenter

                                visible: triggerZone.recording

                                width: visible ? 6 : 0
                                height: 6
                                radius: 3

                                color: triggerZone.recordingPaused
                                    ? "#eed49f"
                                    : "#ed8796"

                                SequentialAnimation {
                                    running: triggerZone.recording &&
                                        !triggerZone.recordingPaused
                                    loops: Animation.Infinite

                                    NumberAnimation {
                                        target: recordingDot
                                        property: "opacity"
                                        to: 0.25
                                        duration: 650
                                    }

                                    NumberAnimation {
                                        target: recordingDot
                                        property: "opacity"
                                        to: 1
                                        duration: 650
                                    }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter

                                visible: triggerZone.recording

                                text: triggerZone.recordingTime +
                                    (triggerZone.recordingPaused ? " PAUSED" : "")

                                color: triggerZone.recordingPaused
                                    ? "#eed49f"
                                    : "#ed8796"

                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                font.weight: Font.Medium
                            }
                        }
                    }
                }
            }
        }

        // Dual tapered neon comet orbit
        Canvas {
            id: downloadOrbit

            anchors.fill: parent

            visible: triggerZone.downloading
            z: 2

            antialiasing: true

            property real phase: 0

            readonly property real animationDuration: 3500

            readonly property real cornerRadius:
                Math.min(13, (height - 2) / 2)

            readonly property real perimeter: {
                const r = cornerRadius

                return 2 * (width - 2 - 2 * r) +
                       2 * (height - 2 - 2 * r) +
                       2 * Math.PI * r
            }

            // Limit Canvas rendering to approximately 30 FPS.
            // This avoids repainting the expensive Canvas every display frame.
            Timer {
                interval: 33
                repeat: true
                running: triggerZone.downloading

                onTriggered: {
                    downloadOrbit.phase =
                        (downloadOrbit.phase +
                         interval / downloadOrbit.animationDuration) % 1
                }
            }

            onPhaseChanged: requestPaint()

            onVisibleChanged: {
                if (visible)
                    requestPaint()
            }

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d")

                ctx.clearRect(0, 0, width, height)

                const w = width
                const h = height
                const r = cornerRadius
                const p = perimeter

                if (p <= 0 || r <= 0)
                    return

                // Return a point at a specific distance along
                // the rounded rectangle perimeter.
                function pointAtDistance(distance) {
                    let d = ((distance % p) + p) % p

                    const topLength = w - 2 - 2 * r
                    const sideLength = h - 2 - 2 * r
                    const arcLength = Math.PI * r / 2

                    // Top edge
                    if (d <= topLength) {
                        return {
                            x: 1 + r + d,
                            y: 1
                        }
                    }

                    d -= topLength

                    // Top-right corner
                    if (d <= arcLength) {
                        const angle = -Math.PI / 2 + d / r

                        return {
                            x: w - 1 - r + Math.cos(angle) * r,
                            y: 1 + r + Math.sin(angle) * r
                        }
                    }

                    d -= arcLength

                    // Right edge
                    if (d <= sideLength) {
                        return {
                            x: w - 1,
                            y: 1 + r + d
                        }
                    }

                    d -= sideLength

                    // Bottom-right corner
                    if (d <= arcLength) {
                        const angle = d / r

                        return {
                            x: w - 1 - r + Math.cos(angle) * r,
                            y: h - 1 - r + Math.sin(angle) * r
                        }
                    }

                    d -= arcLength

                    // Bottom edge
                    if (d <= topLength) {
                        return {
                            x: w - 1 - r - d,
                            y: h - 1
                        }
                    }

                    d -= topLength

                    // Bottom-left corner
                    if (d <= arcLength) {
                        const angle = Math.PI / 2 + d / r

                        return {
                            x: 1 + r + Math.cos(angle) * r,
                            y: h - 1 - r + Math.sin(angle) * r
                        }
                    }

                    d -= arcLength

                    // Left edge
                    if (d <= sideLength) {
                        return {
                            x: 1,
                            y: h - 1 - r - d
                        }
                    }

                    d -= sideLength

                    // Top-left corner
                    const angle = Math.PI + d / r

                    return {
                        x: 1 + r + Math.cos(angle) * r,
                        y: 1 + r + Math.sin(angle) * r
                    }
                }

                // Draw one comet.
                // The tail fades and becomes thinner toward the back.
                function drawComet(headDistance, color) {
                    const trailLength = 42
                    const segments = 12

                    ctx.save()

                    // Draw the trail without expensive per-segment glow.
                    for (let i = 0; i < segments; i++) {
                        const t = (i + 1) / segments

                        const startDistance =
                            headDistance - trailLength +
                            (i / segments) * trailLength

                        const endDistance =
                            headDistance - trailLength +
                            ((i + 1) / segments) * trailLength

                        const start = pointAtDistance(startDistance)
                        const end = pointAtDistance(endDistance)

                        ctx.globalAlpha = 0.025 + (t * t * 0.975)
                        ctx.lineWidth = 0.4 + (t * 1.8)

                        ctx.lineCap = "round"
                        ctx.strokeStyle = color

                        ctx.beginPath()
                        ctx.moveTo(start.x, start.y)
                        ctx.lineTo(end.x, end.y)
                        ctx.stroke()
                    }

                    // Glowing rounded head.
                    const head = pointAtDistance(headDistance)

                    ctx.globalAlpha = 1
                    ctx.fillStyle = color
                    ctx.shadowColor = color
                    ctx.shadowBlur = 10

                    ctx.beginPath()
                    ctx.arc(
                        head.x,
                        head.y,
                        1.5,
                        0,
                        Math.PI * 2
                    )
                    ctx.fill()

                    ctx.restore()
                }

                const offset = phase * p

                // Both comets move in the same direction.
                // The second comet stays 180 degrees opposite.
                drawComet(offset, "#a6ff00")
                drawComet(offset + p / 2, "#00ff9d")
            }
        }

        // Normal Process text
        Text {
            anchors.centerIn: parent

            visible: !triggerZone.effectsEnabled

            text: "Process"
            color: "#c6a0f6"
            font.pixelSize: 10
        }
    }
}
