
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

    implicitWidth: 160
    implicitHeight: visible ? 48 : 0

    property bool dashOpen: false
    property int dashOffset: 0

    margins.left: (Quickshell.screens[0].width / 2) - 80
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

    // Recording state: connect to your recorder
    property bool recording: false

    // OBS recording state
    FileView {
        id: recordingState

        path: Quickshell.env("HOME") +
            "/.local/state/quickshell/recording"

        watchChanges: true

        onLoaded: {
            triggerZone.recording = text().trim() === "true"
        }
    }

    // CAVA data
    property real cavaPeak: 0


    // CAVA process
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
    property bool microphoneInUse: false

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

        // Jangan ikat visibility ke effectsEnabled!
        visible: true

        width: 90
        height: 28
        radius: 14

        color: triggerZone.effectsEnabled
            ? (triggerZone.isHovered || triggerZone.isDragging
                ? "#363a4f"
                : "#24273a")
            : "#24273a"

        border.color: triggerZone.effectsEnabled && dragIndicator.dragProgress !== 0
            ? "#c6a0f6"
            : "#363a4f"

        border.width: 1

        // Content efek hanya dibuat ketika ON.
        Loader {
            anchors.fill: parent
            active: triggerZone.effectsEnabled

            sourceComponent: Component {
                Item {
                    id: effectsContent

                    property real dragProgress: 0

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        // CAVA bars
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

                        // Microphone indicator
                        Image {
                            anchors.verticalCenter: parent.verticalCenter

                            visible: triggerZone.microphoneInUse

                            source: "file://" + Quickshell.shellDir + "/../assets/michropone.png"

                            width: 14
                            height: 14

                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                    }

                    Rectangle {
                        id: recordingDot

                        anchors.left: parent.horizontalCenter
                        anchors.leftMargin: 26
                        anchors.verticalCenter: parent.verticalCenter

                        width: 6
                        height: 6
                        radius: 3

                        color: "#ed8796"
                        visible: triggerZone.recording

                        SequentialAnimation {
                            running: triggerZone.recording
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
                }
            }
        }

        // Tampilan tombol biasa ketika efek OFF.
        Text {
            anchors.centerIn: parent
            visible: !triggerZone.effectsEnabled

            text: "Process"
            color: "#c6a0f6"
            font.pixelSize: 10
        }
    }
}
