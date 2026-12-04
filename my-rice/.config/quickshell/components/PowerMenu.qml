
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../theme"

PopupWindow {
    id: powerMenu

    anchor.window: sideBar
    anchor.rect.x: (Quickshell.screens[0].width / 2) - (implicitWidth / 2)
    anchor.rect.y: (Quickshell.screens[0].height / 2) - (implicitHeight / 2)

    implicitWidth: 496
    implicitHeight: 570

    visible: false
    color: "transparent"

    // Notification history storage
    readonly property string historyPath:
        (Quickshell.env("XDG_DATA_HOME") ||
        (Quickshell.env("HOME") + "/.local/share"))
        + "/quickshell/notifications/history.json"

    property var historyEntries: []

    IpcHandler {
        target: "power"

        function toggle() {
            powerMenu.visible = !powerMenu.visible
        }
    }

    // ----------------------------------------
    // History management
    // ----------------------------------------

    function loadHistory() {
        try {
            const content = historyFile.text().trim()
            const parsed = content ? JSON.parse(content) : []

            if (!Array.isArray(parsed))
                throw new Error("Invalid notification history format")

            historyEntries = parsed

            console.log(
                "[PowerMenu] History loaded:",
                historyEntries.length
            )
        } catch (error) {
            console.error(
                "[PowerMenu] Failed to load history:",
                error
            )

            historyEntries = []
        }
    }

    function removeHistory(index) {
        // ListView displays newest first.
        // Convert displayed index to original JSON index.
        const originalIndex = historyEntries.length - 1 - index

        if (
            originalIndex < 0 ||
            originalIndex >= historyEntries.length
        )
            return

        const updated = historyEntries.slice()
        const removed = updated.splice(originalIndex, 1)

        historyEntries = updated

        saveHistory()

        console.log(
            "[PowerMenu] Removed:",
            removed[0].summary
        )
    }

    function saveHistory() {
        historyFile.setText(
            JSON.stringify(historyEntries, null, 2)
        )
    }

    function clearAllHistory() {
        if (historyEntries.length === 0)
            return

        const previousCount = historyEntries.length

        historyEntries = []
        saveHistory()

        console.log(
            "[PowerMenu] Cleared all notifications:",
            previousCount
        )
    }

    // ----------------------------------------
    // File storage
    // ----------------------------------------

    FileView {
        id: historyFile

        path: powerMenu.historyPath

        atomicWrites: true
        watchChanges: true

        onLoaded: {
            powerMenu.loadHistory()
        }

        onLoadFailed: (error) => {
            console.log(
                "[PowerMenu] History file unavailable:",
                error
            )

            powerMenu.historyEntries = []
        }

        onFileChanged: {
            // Reload when NotificationPopup writes new entries.
            reload()
        }

        onSaved: {
            console.log("[PowerMenu] History updated")
        }

        onSaveFailed: (error) => {
            console.error(
                "[PowerMenu] Failed to save history:",
                error
            )
        }
    }

    // ----------------------------------------
    // Power actions
    // ----------------------------------------

    function executeAction(action) {
        powerMenu.visible = false

        switch (action) {
            case "poweroff":
                Quickshell.execDetached(["systemctl", "poweroff"])
                break

            case "reboot":
                Quickshell.execDetached(["systemctl", "reboot"])
                break

            case "suspend":
                Quickshell.execDetached(["systemctl", "suspend"])
                break

            case "logout":
                Quickshell.execDetached([
                    "loginctl",
                    "terminate-session",
                    Quickshell.env("XDG_SESSION_ID")
                ])
                break

            case "lock":
                Quickshell.execDetached([
                    "/bin/bash",
                    Quickshell.env("HOME") + "/.config/scripts/lock.sh"
                ])
                break

            case "hibernate":
                Quickshell.execDetached(["systemctl", "hibernate"])
                break
        }
    }

    // ----------------------------------------
    // Main container
    // ----------------------------------------

    Rectangle {
        anchors.fill: parent

        radius: 16

        // Higher opacity for better readability.
        color: "#F21B1E27"

        border.color: Colors.panelBorder
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // ─────────────────────────────────
            // Power actions
            // ─────────────────────────────────

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    Layout.alignment: Qt.AlignHCenter

                    text: "What do you want to do?"
                    font.pixelSize: 11
                    color: Colors.textSecondary
                }

                GridLayout {
                    Layout.fillWidth: true

                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [
                            {
                                icon: "⏻",
                                label: "Power Off",
                                action: "poweroff",
                                accent: "#e05c5c"
                            },
                            {
                                icon: "↺",
                                label: "Reboot",
                                action: "reboot",
                                accent: "#E572B4"
                            },
                            {
                                icon: "⏾",
                                label: "Suspend",
                                action: "suspend",
                                accent: "#579bdf"
                            },
                            {
                                icon: "[↩",
                                label: "Logout",
                                action: "logout",
                                accent: "#78c878"
                            },
                            {
                                icon: "🔒︎",
                                label: "Lock",
                                action: "lock",
                                accent: "#E5B000"
                            },
                            {
                                icon: "❄",
                                label: "Hibernate",
                                action: "hibernate",
                                accent: "#42bfc0"
                            }
                        ]

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 64

                            radius: 14

                            property bool hovered: actionMouse.containsMouse

                            color: hovered
                                ? Qt.rgba(1, 1, 1, 0.12)
                                : Qt.rgba(1, 1, 1, 0.07)

                            border.color: hovered
                                ? modelData.accent
                                : Colors.panelBorder

                            border.width: 1

                            Behavior on color {
                                ColorAnimation { duration: 150 }
                            }

                            Behavior on border.color {
                                ColorAnimation { duration: 150 }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter

                                    text: modelData.icon
                                    font.pixelSize: 22

                                    color: hovered
                                        ? modelData.accent
                                        : Qt.rgba(1, 1, 1, 0.65)

                                    Behavior on color {
                                        ColorAnimation { duration: 150 }
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter

                                    text: modelData.label
                                    font.pixelSize: 9

                                    color: hovered
                                        ? "#ffffff"
                                        : Qt.rgba(1, 1, 1, 0.65)

                                    Behavior on color {
                                        ColorAnimation { duration: 150 }
                                    }
                                }
                            }

                            MouseArea {
                                id: actionMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                onClicked: {
                                    powerMenu.executeAction(modelData.action)
                                }
                            }
                        }
                    }
                }
            }

            // ─────────────────────────────────
            // Divider
            // ─────────────────────────────────

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Colors.panelBorder
            }

            // ─────────────────────────────────
            // Notification header
            // ─────────────────────────────────

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Notifications"
                    font.pixelSize: 12
                    font.bold: true
                    color: Colors.textPrimary
                }

                Text {
                    text: "(" + powerMenu.historyEntries.length + ")"

                    font.pixelSize: 10
                    color: Colors.textSecondary
                }

                Item {
                    Layout.fillWidth: true
                }

                // Clear all button

                Rectangle {
                    Layout.preferredWidth: 66
                    Layout.preferredHeight: 27

                    radius: 7

                    color: clearAllMouse.containsMouse
                        ? Qt.rgba(0.91, 0.35, 0.35, 0.20)
                        : Qt.rgba(1, 1, 1, 0.07)

                    border.color: clearAllMouse.containsMouse
                        ? "#e87878"
                        : Colors.panelBorder

                    border.width: 1

                    opacity: powerMenu.historyEntries.length > 0
                        ? 1.0
                        : 0.4

                    Behavior on color {
                        ColorAnimation { duration: 150 }
                    }

                    Text {
                        anchors.centerIn: parent

                        text: "Clear all"
                        font.pixelSize: 9
                        font.bold: true

                        color: clearAllMouse.containsMouse
                            ? "#ff9999"
                            : Colors.textSecondary
                    }

                    MouseArea {
                        id: clearAllMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: powerMenu.historyEntries.length > 0
                            ? Qt.PointingHandCursor
                            : Qt.ArrowCursor

                        enabled: powerMenu.historyEntries.length > 0

                        onClicked: {
                            powerMenu.clearAllHistory()
                        }
                    }
                }
            }

            // ─────────────────────────────────
            // Notification history
            // ─────────────────────────────────

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true

                radius: 12

                // More solid notification area.
                color: Qt.rgba(0, 0, 0, 0.16)

                border.color: Colors.panelBorder
                border.width: 1

                clip: true

                ListView {
                    id: notificationList

                    anchors.fill: parent
                    anchors.margins: 8

                    spacing: 6
                    clip: true

                    model: powerMenu.historyEntries.slice().reverse()

                    delegate: Rectangle {
                        id: notificationCard

                        required property int index
                        required property string summary
                        required property string body
                        required property string appName
                        required property int urgency
                        required property var timestamp

                        width: notificationList.width
                        height: 76

                        radius: 10

                        // More visible notification cards.
                        color: Qt.rgba(1, 1, 1, 0.085)

                        border.color: Colors.panelBorder
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            // Notification type / urgency indicator
                            Rectangle {
                                Layout.preferredWidth: 3
                                Layout.fillHeight: true

                                radius: 2

                                color: {
                                    // Urgent always takes priority
                                    if (notificationCard.urgency === 2)
                                        return "#e05c5c"

                                    // System notification
                                    if (
                                        notificationCard.appName.trim().toLowerCase() === "system"
                                    )
                                        return "#579bdf"

                                    // Other applications
                                    return "#78c878"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 3

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    Text {
                                        Layout.fillWidth: true

                                        text: notificationCard.summary
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Colors.textPrimary

                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: notificationCard.appName
                                        font.pixelSize: 8
                                        color: Colors.textSecondary

                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    text: notificationCard.body
                                    font.pixelSize: 9
                                    color: Colors.textSecondary

                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: {
                                        const date = new Date(
                                            notificationCard.timestamp
                                        )

                                        return isNaN(date.getTime())
                                            ? ""
                                            : date.toLocaleString()
                                    }

                                    font.pixelSize: 8
                                    color: Colors.textSecondary
                                }
                            }

                            // Remove individual notification

                            Text {
                                text: "×"
                                font.pixelSize: 17

                                color: removeHover.containsMouse
                                    ? "#e87878"
                                    : Colors.textSecondary

                                MouseArea {
                                    id: removeHover

                                    anchors.fill: parent
                                    anchors.margins: -5

                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: {
                                        powerMenu.removeHistory(
                                            notificationCard.index
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Empty state

                    Text {
                        anchors.centerIn: parent

                        visible: notificationList.count === 0

                        text: "No notifications yet"
                        font.pixelSize: 10
                        color: Colors.textSecondary
                    }
                }
            }
        }
    }
}