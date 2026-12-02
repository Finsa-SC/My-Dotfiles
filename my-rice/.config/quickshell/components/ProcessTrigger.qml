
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

        running: true

        stdout: SplitParser {
            splitMarker: "\n"

            onRead: data => {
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

    HoverHandler {
        onHoveredChanged: triggerZone.isHovered = hovered
    }

    MouseArea {
        anchors.fill: parent
        preventStealing: true

        onPressed: mouse => {
            triggerZone.isDragging = true
            triggerZone.dragStartY = mouse.y
        }

        onPositionChanged: mouse => {
            if (!triggerZone.isDragging)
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

        width: 90
        height: 28
        radius: 14

        color: triggerZone.isHovered || triggerZone.isDragging
            ? "#363a4f"
            : "#24273a"

        border.color: dragIndicator.dragProgress !== 0
            ? "#c6a0f6"
            : "#363a4f"

        border.width: 1

        Behavior on color {
            ColorAnimation { duration: 150 }
        }

        Behavior on border.color {
            ColorAnimation { duration: 150 }
        }

        Item {
            id: dragIndicator

            anchors.fill: parent

            property real dragProgress: 0

            // Five mirrored bars
            Row {
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    model: 5

                    Rectangle {
                        required property int index

                        readonly property real weight: [
                            0.35,
                            0.65,
                            1.0,
                            0.65,
                            0.35
                        ][index]

                        width: 3

                        height: Math.max(
                            2,
                            triggerZone.cavaPeak * 22 * weight
                        )

                        radius: 2

                        color: dragIndicator.dragProgress !== 0
                            ? "#c6a0f6"
                            : "#2424FF"

                        anchors.verticalCenter: parent.verticalCenter

                        Behavior on height {
                            NumberAnimation {
                                duration: 80
                                easing.type: Easing.OutQuad
                            }
                        }

                        Behavior on color {
                            ColorAnimation { duration: 150 }
                        }
                    }
                }
            }

            // Recording indicator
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

                opacity: 1

                SequentialAnimation {
                    running: triggerZone.recording
                    loops: Animation.Infinite

                    NumberAnimation {
                        target: recordingDot
                        property: "opacity"
                        to: 0.25
                        duration: 650
                        easing.type: Easing.InOutSine
                    }

                    NumberAnimation {
                        target: recordingDot
                        property: "opacity"
                        to: 1
                        duration: 650
                        easing.type: Easing.InOutSine
                    }
                }

                Connections {
                    target: triggerZone

                    function onRecordingChanged() {
                        if (!triggerZone.recording)
                            recordingDot.opacity = 1
                    }
                }
            }
        }
    }
}
