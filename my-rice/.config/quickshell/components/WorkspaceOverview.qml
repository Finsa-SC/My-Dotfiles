
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../theme"

PanelWindow {
    id: overview

    visible: false
    color: "transparent"
    exclusiveZone: 0

    WlrLayershell.keyboardFocus: visible
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function open() {
        Hyprland.refreshWorkspaces()
        visible = true
        Qt.callLater(() => keyboardFocusItem.forceActiveFocus())
    }

    function close() {
        visible = false
    }

    function toggle() {
        if (visible)
            close()
        else
            open()
    }

    function workspaceFor(id) {
        const list = Hyprland.workspaces.values

        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id)
                return list[i]
        }

        return null
    }

    function activateWorkspace(id) {
        const workspace = workspaceFor(id)

        if (workspace) {
            workspace.activate()
        } else {
            const request = Hyprland.usingLua
                ? "hl.dsp.focus({workspace = '" + id + "'})"
                : "workspace " + id

            Hyprland.dispatch(request)
        }

        close()
    }

    Item {
        id: keyboardFocusItem
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: overview.close()
    }

    // Backdrop
    MouseArea {
        anchors.fill: parent
        onClicked: overview.close()
    }

    // Main panel
    Rectangle {
        id: panel

        anchors.centerIn: parent

        width: Math.min(parent.width - 48, 760)
        height: Math.min(parent.height - 48, 570)

        radius: 16
        color: Colors.panelBg
        border.color: Colors.panelBorder
        border.width: 1

        // Prevent clicks inside the panel from closing it.
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 28
            spacing: 22

            // Header
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 3

                    Text {
                        text: "Workspace Overview"
                        color: Colors.textPrimary
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: "5 × 5  ·  25 workspaces"
                        color: Colors.textSecondary
                        font.pixelSize: 11
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: "ESC"
                    color: Colors.textSecondary
                    font.pixelSize: 11
                }
            }

            // Workspace grid
            GridLayout {
                id: workspaceGrid

                Layout.fillWidth: true
                Layout.fillHeight: true

                columns: 5
                rows: 5
                rowSpacing: 10
                columnSpacing: 10

                Repeater {
                    model: 25

                    delegate: Rectangle {
                        id: workspaceCell

                        required property int index

                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        radius: 7

                        property int workspaceId: index + 1
                        property var workspace:
                            overview.workspaceFor(workspaceId)

                        property bool isActive:
                            Hyprland.focusedWorkspace
                            && Hyprland.focusedWorkspace.id === workspaceId

                        property bool exists: workspace !== null

                        color: isActive
                            ? Colors.wsActive
                            : hovered
                                ? Qt.rgba(1, 1, 1, 0.10)
                                : Colors.wsBg

                        border.width: isActive ? 2 : 1
                        border.color: isActive
                            ? Colors.blue
                            : Colors.panelBorder

                        property bool hovered: false

                        Behavior on color {
                            ColorAnimation { duration: 120 }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter

                                text: workspaceCell.workspaceId
                                font.pixelSize: 22
                                font.weight: workspaceCell.isActive
                                    ? Font.Bold
                                    : Font.Medium

                                color: workspaceCell.isActive
                                    ? Colors.bg
                                    : Colors.textPrimary
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter

                                width: 5
                                height: 5
                                radius: 3

                                visible: workspaceCell.exists
                                color: workspaceCell.isActive
                                    ? Colors.bg
                                    : Colors.green
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true

                            onEntered: workspaceCell.hovered = true
                            onExited: workspaceCell.hovered = false

                            onClicked: overview.activateWorkspace(
                                workspaceCell.workspaceId
                            )
                        }
                    }
                }
            }

            // Footer
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "● Active workspace"
                    color: Colors.textSecondary
                    font.pixelSize: 10
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: "Click to switch"
                    color: Colors.textSecondary
                    font.pixelSize: 10
                }
            }
        }
    }
}
