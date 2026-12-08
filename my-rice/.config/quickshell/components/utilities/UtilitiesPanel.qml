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

    // Ukuran panel mengikuti konten + padding 12px di setiap sisi.
    implicitWidth: panelContent.implicitWidth + 24
    implicitHeight: panelContent.implicitHeight + 24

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
        wifiTile.refresh()
        bluetoothTile.refresh()
    }

    function close(): void {
        _open = false
    }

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
                    Layout.fillWidth: true
                }

                Text {
                    text: "×"
                    color: Colors.textSecondary
                    font.pixelSize: 21

                    anchors.right: parent.right
                    anchors.top: parent.top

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
                spacing: 8

                WifiTile {
                    id: wifiTile
                    width: 110
                }

                BluetoothTile {
                    id: bluetoothTile
                    width: 90
                }
            }
        }
    }
}
