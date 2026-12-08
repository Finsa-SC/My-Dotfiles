
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import "../../theme"

Rectangle {
    id: root

    // ─────────────────────────────────
    // State
    // ─────────────────────────────────

    property bool bluetoothEnabled: false
    property bool scanning: false
    property bool expanded: false
    property bool busy: false

    property var devices: []

    property string selectedAddress: ""
    property string message: ""

    implicitHeight: 66
    radius: 11

    color: Colors.surface

    border.width: 1
    border.color: bluetoothEnabled
        ? Colors.accent
        : Colors.panelBorder

    Behavior on color {
        ColorAnimation { duration: 160 }
    }

    // ─────────────────────────────────
    // Helpers
    // ─────────────────────────────────

    function runProcess(proc) {
        proc.running = false
        proc.running = true
    }

    function parseDevice(line) {
        let match = line.match(
            /^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$/
        )

        if (!match)
            return null

        return {
            address: match[1].toUpperCase(),
            name: match[2].trim()
        }
    }

    function updateDevice(line, mode) {
        let parsed = parseDevice(line.trim())

        if (!parsed)
            return

        let updated = devices.slice()
        let index = -1

        for (let i = 0; i < updated.length; i++) {
            if (updated[i].address === parsed.address) {
                index = i
                break
            }
        }

        if (index === -1) {
            updated.push({
                address: parsed.address,
                name: parsed.name,
                paired: false,
                connected: false
            })

            index = updated.length - 1
        }

        let device = Object.assign({}, updated[index])

        device.name = parsed.name || device.name

        if (mode === "paired")
            device.paired = true

        if (mode === "connected")
            device.connected = true

        updated[index] = device
        devices = updated
    }

    function refresh() {
        runProcess(powerStatus)
    }

    function refreshDevices() {
        if (!bluetoothEnabled)
            return

        devices = []
        runProcess(deviceList)
    }

    function scan() {
        if (!bluetoothEnabled || scanning || busy)
            return

        scanning = true
        message = "Scanning for devices..."

        runProcess(scanProcess)
    }

    function toggle() {
        if (busy)
            return

        busy = true

        powerToggle.command = [
            "bluetoothctl",
            "power",
            bluetoothEnabled ? "off" : "on"
        ]

        runProcess(powerToggle)
    }

    function selectDevice(address) {
        selectedAddress = address
        message = ""

        infoProcess.command = [
            "bluetoothctl",
            "info",
            address
        ]

        runProcess(infoProcess)
    }

    function getDevice(address) {
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].address === address)
                return devices[i]
        }

        return null
    }

    function deviceAction(address) {
        if (busy || !address)
            return

        let device = getDevice(address)

        if (!device)
            return

        busy = true

        if (device.connected) {
            message = "Disconnecting..."

            actionProcess.command = [
                "bluetoothctl",
                "disconnect",
                address
            ]
        } else if (device.paired) {
            message = "Connecting..."

            actionProcess.command = [
                "bluetoothctl",
                "connect",
                address
            ]
        } else {
            message = "Pairing and connecting..."

            actionProcess.command = [
                "bash",
                "-c",
                'bluetoothctl pair "$1" && ' +
                'bluetoothctl trust "$1" && ' +
                'bluetoothctl connect "$1"',
                "bluetooth-pair",
                address
            ]
        }

        runProcess(actionProcess)
    }

    function forget(address) {
        if (busy || !address)
            return

        let device = getDevice(address)

        if (!device || !device.paired)
            return

        busy = true
        message = "Removing device..."

        forgetProcess.command = [
            "bluetoothctl",
            "remove",
            address
        ]

        runProcess(forgetProcess)
    }

    // ─────────────────────────────────
    // Bluetooth power status
    // ─────────────────────────────────

    Process {
        id: powerStatus

        command: ["bluetoothctl", "show"]
        running: false

        property bool found: false

        stdout: SplitParser {
            onRead: data => {
                let line = data.trim()

                if (line.startsWith("Powered:")) {
                    powerStatus.found = true

                    root.bluetoothEnabled =
                        line.split(":")[1].trim() === "yes"
                }
            }
        }

        onStarted: found = false

        onExited: {
            if (!found)
                root.bluetoothEnabled = false

            if (root.bluetoothEnabled)
                root.refreshDevices()
            else {
                root.devices = []
                root.scanning = false
            }
        }
    }

    // ─────────────────────────────────
    // Device discovery
    // ─────────────────────────────────

    Process {
        id: deviceList

        command: ["bluetoothctl", "devices"]
        running: false

        stdout: SplitParser {
            onRead: data => root.updateDevice(data, "all")
        }

        onExited: {
            root.runProcess(pairedList)
        }
    }

    Process {
        id: pairedList

        command: ["bluetoothctl", "devices", "Paired"]
        running: false

        stdout: SplitParser {
            onRead: data => root.updateDevice(data, "paired")
        }

        onExited: {
            root.runProcess(connectedList)
        }
    }

    Process {
        id: connectedList

        command: ["bluetoothctl", "devices", "Connected"]
        running: false

        stdout: SplitParser {
            onRead: data => root.updateDevice(data, "connected")
        }

        onExited: {
            root.devices = root.devices.slice().sort((a, b) => {
                if (a.connected !== b.connected)
                    return a.connected ? -1 : 1

                if (a.paired !== b.paired)
                    return a.paired ? -1 : 1

                return a.name.localeCompare(b.name)
            })
        }
    }

    // ─────────────────────────────────
    // Bluetooth scanning
    // ─────────────────────────────────

    Process {
        id: scanProcess

        command: [
            "bluetoothctl",
            "--timeout",
            "8",
            "scan",
            "on"
        ]

        running: false

        stdout: SplitParser {
            onRead: data => {
                let line = data.trim()

                if (line.startsWith("Device "))
                    root.updateDevice(line, "all")
            }
        }

        onExited: {
            root.scanning = false
            root.message = ""

            root.refreshDevices()
        }
    }

    // ─────────────────────────────────
    // Power toggle
    // ─────────────────────────────────

    Process {
        id: powerToggle

        running: false

        onExited: {
            root.busy = false
            root.refresh()
        }
    }

    // ─────────────────────────────────
    // Device information
    // ─────────────────────────────────

    Process {
        id: infoProcess

        running: false

        property bool paired: false
        property bool connected: false

        onStarted: {
            paired = false
            connected = false
        }

        stdout: SplitParser {
            onRead: data => {
                let line = data.trim()

                if (line.startsWith("Paired:"))
                    infoProcess.paired =
                        line.split(":")[1].trim() === "yes"

                if (line.startsWith("Connected:"))
                    infoProcess.connected =
                        line.split(":")[1].trim() === "yes"
            }
        }

        onExited: {
            let updated = root.devices.slice()

            for (let i = 0; i < updated.length; i++) {
                if (updated[i].address === root.selectedAddress) {
                    let device = Object.assign({}, updated[i])

                    device.paired = paired
                    device.connected = connected

                    updated[i] = device
                    break
                }
            }

            root.devices = updated
        }
    }

    // ─────────────────────────────────
    // Connect / disconnect / pair
    // ─────────────────────────────────

    Process {
        id: actionProcess

        running: false

        onExited: (exitCode, exitStatus) => {
            root.busy = false

            root.message = exitCode === 0
                ? "Device operation completed"
                : "Device operation failed"

            refreshTimer.restart()
        }
    }

    Process {
        id: forgetProcess

        running: false

        onExited: (exitCode, exitStatus) => {
            root.busy = false

            root.message = exitCode === 0
                ? "Device removed"
                : "Unable to remove device"

            root.selectedAddress = ""
            refreshTimer.restart()
        }
    }

    Timer {
        id: refreshTimer

        interval: 1000
        repeat: false

        onTriggered: {
            root.message = ""
            root.refreshDevices()

            if (root.selectedAddress)
                root.selectDevice(root.selectedAddress)
        }
    }

    // ─────────────────────────────────
    // Tile interaction
    // ─────────────────────────────────

    MouseArea {
        anchors.fill: parent
        anchors.rightMargin: 30

        cursorShape: Qt.PointingHandCursor

        onClicked: root.toggle()
    }

    Column {
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
            leftMargin: 11
        }

        spacing: 4

        Text {
            text: "󰂯"
            font.pixelSize: 16

            color: root.bluetoothEnabled
                ? Colors.textPrimary
                : Colors.textSecondary
        }

        Text {
            text: "Bluetooth"

            color: Colors.textPrimary
            font.pixelSize: 10
            font.bold: true
        }

        Text {
            text: root.bluetoothEnabled
                ? root.devices.filter(d => d.connected).length
                    + " Connected"
                : "Disabled"

            color: Colors.textSecondary
            font.pixelSize: 9
        }
    }

    // Expand button
    Rectangle {
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
            rightMargin: 5
        }

        width: 23
        height: 28
        radius: 7

        color: root.expanded
            ? Colors.panelBg
            : "transparent"

        Text {
            anchors.centerIn: parent

            text: root.expanded ? "‹" : "›"

            color: Colors.textPrimary
            font.pixelSize: 17
        }

        MouseArea {
            anchors.fill: parent

            cursorShape: Qt.PointingHandCursor

            onClicked: {
                root.expanded = !root.expanded

                if (root.expanded && root.bluetoothEnabled)
                    root.refreshDevices()
            }
        }
    }

    // ─────────────────────────────────
    // Bluetooth popup
    // ─────────────────────────────────

    PopupWindow {
        id: bluetoothPopup

        anchor.item: root
        anchor.edges: Edges.Right | Edges.Top
        anchor.gravity: Edges.Right | Edges.Top
        anchor.margins.left: 12

        visible: root.expanded

        width: 340
        height: popupContent.implicitHeight + 24

        color: "transparent"

        Rectangle {
            anchors.fill: parent

            radius: 16
            color: Colors.panelBg

            border.width: 1
            border.color: Colors.panelBorder

            Column {
                id: popupContent

                anchors {
                    fill: parent
                    margins: 13
                }

                spacing: 10

                // Header
                Row {
                    width: parent.width
                    height: 25

                    Text {
                        id: panel_title
                        text: "Bluetooth Devices"

                        color: Colors.textPrimary
                        font.pixelSize: 13
                        font.bold: true

                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.scanning ? " Scanning..." : " ↻"

                        color: Colors.accent
                        font.pixelSize: 15

                        anchors.left: panel_title.right

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6

                            cursorShape: Qt.PointingHandCursor

                            onClicked: root.scan()
                        }
                    }

                    Text {
                        id: closeButton

                        text: "×"
                        color: Colors.textSecondary
                        font.pixelSize: 20

                        anchors {
                            right: parent.right
                            top: parent.top
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.expanded = false
                        }
                    }
                }

                // Bluetooth disabled
                Text {
                    visible: !root.bluetoothEnabled

                    text: "Bluetooth is disabled."

                    color: Colors.textSecondary
                    font.pixelSize: 11
                }

                // Empty state
                Text {
                    visible: root.bluetoothEnabled
                        && !root.scanning
                        && root.devices.length === 0

                    text: "No devices found. Start scanning."

                    color: Colors.textSecondary
                    font.pixelSize: 11
                }

                // Device list
                ListView {
                    id: deviceListView

                    width: parent.width

                    height: root.bluetoothEnabled
                        ? Math.min(contentHeight, 220)
                        : 0

                    clip: true
                    spacing: 5

                    model: root.devices

                    delegate: Rectangle {
                        required property var modelData

                        width: ListView.view.width
                        height: 58

                        radius: 9

                        color: modelData.address === root.selectedAddress
                            ? Colors.accentDim
                            : Colors.surface

                        border.width: 1

                        border.color: modelData.connected
                            ? Colors.accent
                            : modelData.address === root.selectedAddress
                                ? Colors.panelBorder
                                : "transparent"

                        Row {
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 10
                            }

                            spacing: 9

                            Text {
                                text: "󰂱"

                                color: modelData.connected
                                    ? Colors.accent
                                    : Colors.textSecondary

                                font.pixelSize: 17

                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter

                                width: parent.width - 75

                                spacing: 4

                                Text {
                                    text: modelData.name

                                    color: modelData.connected
                                        ? Colors.accent
                                        : Colors.textPrimary

                                    font.pixelSize: 11
                                    font.bold: true

                                    width: parent.width

                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: modelData.connected
                                        ? "Connected"
                                        : modelData.paired
                                            ? "Paired"
                                            : "Available"

                                    color: Colors.textSecondary
                                    font.pixelSize: 9
                                }
                            }

                            Text {
                                visible: modelData.connected

                                text: "✓"

                                color: Colors.green
                                font.pixelSize: 13

                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: {
                                root.selectDevice(modelData.address)
                            }
                        }
                    }
                }

                // Selected device
                Column {
                    width: parent.width

                    spacing: 8

                    visible: root.selectedAddress !== ""

                    Rectangle {
                        width: parent.width
                        height: 1

                        color: Colors.panelBorder
                    }

                    Text {
                        text: {
                            let device = root.getDevice(root.selectedAddress)
                            return device ? device.name : root.selectedAddress
                        }

                        color: Colors.textPrimary
                        font.pixelSize: 12
                        font.bold: true

                        width: parent.width
                        elide: Text.ElideRight
                    }

                    Text {
                        text: root.selectedAddress

                        color: Colors.textSecondary
                        font.pixelSize: 9
                        font.family: "monospace"
                    }

                    Row {
                        spacing: 7

                        Rectangle {
                            width: 105
                            height: 31

                            radius: 8
                            color: Colors.accentDim

                            Text {
                                anchors.centerIn: parent

                                text: {
                                    let device = root.getDevice(root.selectedAddress)

                                    if (!device)
                                        return "Connect"

                                    if (device.connected)
                                        return "Disconnect"

                                    if (device.paired)
                                        return "Connect"

                                    return "Pair"
                                }

                                color: Colors.textPrimary
                                font.pixelSize: 10
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent

                                enabled: !root.busy

                                cursorShape: Qt.PointingHandCursor

                                onClicked: {
                                    root.deviceAction(root.selectedAddress)
                                }
                            }
                        }

                        Rectangle {
                            width: 75
                            height: 31

                            radius: 8

                            color: Colors.surface
                            border.width: 1
                            border.color: Colors.panelBorder

                            visible: {
                                let device = root.getDevice(root.selectedAddress)
                                return device && device.paired
                            }

                            Text {
                                anchors.centerIn: parent

                                text: "Forget"

                                color: Colors.textSecondary
                                font.pixelSize: 10
                            }

                            MouseArea {
                                anchors.fill: parent

                                enabled: !root.busy

                                cursorShape: Qt.PointingHandCursor

                                onClicked: root.forget(root.selectedAddress)
                            }
                        }
                    }

                    Text {
                        text: root.message

                        color: Colors.textSecondary
                        font.pixelSize: 9

                        visible: root.message !== ""

                        wrapMode: Text.Wrap
                        width: parent.width
                    }
                }

                // Scan button
                Rectangle {
                    width: parent.width
                    height: 32

                    radius: 8

                    color: Colors.surface
                    border.width: 1
                    border.color: Colors.panelBorder

                    Text {
                        anchors.centerIn: parent

                        text: root.scanning
                            ? "Scanning..."
                            : "Scan for devices"

                        color: Colors.textPrimary
                        font.pixelSize: 10
                        font.bold: true
                    }

                    MouseArea {
                        anchors.fill: parent

                        enabled: root.bluetoothEnabled
                            && !root.scanning
                            && !root.busy

                        cursorShape: Qt.PointingHandCursor

                        onClicked: root.scan()
                    }
                }
            }
        }
    }

    Component.onCompleted: refresh()
}
