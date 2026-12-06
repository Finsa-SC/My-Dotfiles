import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "."

PanelWindow {
    id: root

    property bool _open: false
    property bool bluetoothEnabled: false

    width: 220
    height: panelContent.implicitHeight + 24

    anchors {
        top: true
        left: true
    }

    margins {
        top: 72
        left: 56
    }

    exclusiveZone: 0
    aboveWindows: true
    focusable: _open
    visible: _open
    color: "transparent"

    function open(): void {
        _open = true
        refreshBluetooth()
    }

    function close(): void {
        _open = false
    }

    function runProcess(proc): void {
        proc.running = false
        proc.running = true
    }

    // ─────────────────────────────────
    // Bluetooth
    // ─────────────────────────────────

    function refreshBluetooth(): void {
        runProcess(bluetoothStatus)
    }

    function toggleBluetooth(): void {
        bluetoothToggle.command = [
            "bluetoothctl", "power",
            bluetoothEnabled ? "off" : "on"
        ]

        runProcess(bluetoothToggle)
    }

    Process {
        id: bluetoothStatus

        command: ["bluetoothctl", "show"]
        running: false

        stdout: SplitParser {
            onRead: data => {
                let line = data.trim()

                if (line.startsWith("Powered:")) {
                    root.bluetoothEnabled =
                        line.split(":")[1].trim() === "yes"
                }
            }
        }
    }

    Process {
        id: bluetoothToggle

        running: false

        onExited: {
            root.refreshBluetooth()
        }
    }

    // ─────────────────────────────────
    // Quick Settings
    // ─────────────────────────────────

    Rectangle {
        anchors.fill: parent

        radius: 16
        color: Colors.panelBg

        border.width: 1
        border.color: Colors.panelBorder

        Column {
            id: panelContent

            anchors {
                fill: parent
                margins: 12
            }

            spacing: 12

            // Header
            Row {
                width: parent.width
                height: 22

                Text {
                    text: "Quick Settings"
                    color: Colors.textPrimary
                    font.pixelSize: 13
                    font.bold: true

                    anchors.verticalCenter: parent.verticalCenter
                }

                Item {
                    width: 1
                    height: 1
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter

                    text: "×"
                    color: Colors.textSecondary
                    font.pixelSize: 21

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            // Tiles
            Row {
                width: parent.width
                spacing: 8

                WifiTile {
                    width: (parent.width - 8) * 0.62
                }

                // BluetoothTile nanti di sini
            }
        }
    }
}