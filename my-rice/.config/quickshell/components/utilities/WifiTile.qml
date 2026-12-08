import Quickshell
import Quickshell.Wayland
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

    property bool wifiEnabled: false
    property bool scanning: false
    property bool expanded: false

    property var networks: []

    property string activeConnection: ""
    property string activeConnectionId: ""
    property string selectedSsid: ""

    property string password: ""
    property string message: ""

    property string ipAddress: ""
    property string gateway: ""
    property string dns: ""

    property bool passwordDialogOpen: false
    property string pendingSsid: ""
    property string wifiActionMode: ""
    property string pendingProfile: ""
    property string wifiError: ""

    property var profileCandidates: []
    property int profileIndex: 0
    property string profileSsidValue: ""

    implicitHeight: 66
    radius: 11

    color: Colors.surface

    border.width: 1
    border.color: wifiEnabled ? Colors.wifiOn : Colors.panelBorder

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

    function tryNextProfile() {
        if (profileIndex >= profileCandidates.length) {
            // Tidak ada profile tersimpan yang cocok dengan SSID.
            let network = getNetwork(pendingSsid)

            if (!network) {
                message = "Network not found. Please scan again."
                wifiActionMode = ""
                return
            }

            if (network.security !== "") {
                password = ""
                passwordDialogOpen = true
                message = "No saved credentials found"
                return
            }

            // Jaringan terbuka: langsung hubungkan.
            wifiActionMode = "connect-new"

            wifiAction.command = [
                "nmcli", "--wait", "20",
                "device", "wifi", "connect",
                pendingSsid
            ]

            message = "Connecting to " + pendingSsid + "..."
            runProcess(wifiAction)
            return
        }

        let candidate = profileCandidates[profileIndex]

        profileSsidValue = ""

        profileSsidLookup.command = [
            "nmcli", "-g", "802-11-wireless.ssid",
            "connection", "show",
            "uuid", candidate.uuid
        ]

        runProcess(profileSsidLookup)
    }

    function splitNmcli(line) {
        let result = []
        let field = ""
        let escaped = false

        for (let i = 0; i < line.length; i++) {
            let ch = line[i]

            if (escaped) {
                field += ch
                escaped = false
            } else if (ch === "\\") {
                escaped = true
            } else if (ch === ":") {
                result.push(field)
                field = ""
            } else {
                field += ch
            }
        }

        if (escaped)
            field += "\\"

        result.push(field)
        return result
    }

    function refresh() {
        activeConnection = ""
        activeConnectionId = ""

        ipAddress = ""
        gateway = ""
        dns = ""

        runProcess(radioStatus)
        runProcess(activeProfile)
        runProcess(activeSsid)

        runProcess(savedProfiles)
    }

    function scan() {
        if (!wifiEnabled || scanning)
            return

        networks = []
        scanning = true
        runProcess(wifiScan)
    }

    function toggle() {
        radioToggle.command = [
            "nmcli", "radio", "wifi",
            wifiEnabled ? "off" : "on"
        ]

        runProcess(radioToggle)
    }

    function connect(ssid) {
        if (!ssid || !wifiEnabled)
            return

        selectedSsid = ssid
        pendingSsid = ssid

        pendingProfile = ""
        profileCandidates = []
        profileIndex = 0
        profileSsidValue = ""

        password = ""
        wifiError = ""
        message = ""

        profileLookup.command = [
            "nmcli", "-t", "-e", "yes",
            "-f", "NAME,UUID,TYPE",
            "connection", "show"
        ]

        wifiActionMode = "profile-lookup"
        message = "Checking saved connections..."

        runProcess(profileLookup)
    }

    function submitPassword() {
        if (!password || !pendingSsid)
            return

        passwordDialogOpen = false
        wifiError = ""

        // Existing saved profile: update its credentials.
        if (pendingProfile !== "") {
            profilePassword.command = [
                "nmcli", "connection", "modify",
                "id", pendingProfile,
                "wifi-sec.psk", password
            ]

            wifiActionMode = "saved-update"
            message = "Updating saved credentials..."

            runProcess(profilePassword)
            return
        }

        // No saved profile: create a new connection.
        wifiActionMode = "connect-new"

        wifiAction.command = [
            "nmcli", "--wait", "20",
            "device", "wifi", "connect",
            pendingSsid,
            "password", password
        ]

        message = "Connecting to " + pendingSsid + "..."

        runProcess(wifiAction)
    }

    function disconnect() {
        if (!activeConnectionId)
            return

        wifiAction.command = [
            "nmcli", "connection", "down",
            "id", activeConnectionId
        ]

        message = "Disconnecting..."
        runProcess(wifiAction)
    }

    function forget(ssid) {
        if (!ssid)
            return

        let network = getNetwork(ssid)

        if (!network || !network.savedProfile)
            return

        wifiAction.command = [
            "nmcli", "connection", "delete",
            "id", network.savedProfile
        ]

        message = "Removing saved network..."
        runProcess(wifiAction)
    }

    function getNetwork(ssid) {
        for (let i = 0; i < networks.length; i++) {
            if (networks[i].ssid === ssid)
                return networks[i]
        }

        return null
    }

    function signalLevel(signal) {
        if (signal >= 80) return 4
        if (signal >= 60) return 3
        if (signal >= 40) return 2
        return 1
    }

    function signalStatus(signal) {
        if (signal >= 80) return "Very Good"
        if (signal >= 60) return "Good"
        if (signal >= 40) return "Fair"
        if (signal >= 20) return "Bad"
        return "Very Bad"
    }

    function signalColor(signal) {
        if (signal >= 80) return Colors.signalVeryGood
        if (signal >= 60) return Colors.signalGood
        if (signal >= 40) return Colors.signalFair
        if (signal >= 20) return Colors.signalBad
        return Colors.signalVeryBad
    }

    // ─────────────────────────────────
    // Wi-Fi radio status
    // ─────────────────────────────────

    Process {
        id: radioStatus

        command: ["nmcli", "-t", "-f", "WIFI", "radio"]
        running: false

        stdout: SplitParser {
            onRead: data => {
                root.wifiEnabled = data.trim() === "enabled"
            }
        }

        onExited: {
            if (root.wifiEnabled) {
                root.scan()
            } else {
                root.networks = []
                root.scanning = false
            }
        }
    }

    // ─────────────────────────────────
    // Active connection
    // ─────────────────────────────────

    Process {
        id: activeProfile

        command: [
            "nmcli", "-t", "-e", "yes",
            "-f", "NAME,TYPE",
            "connection", "show", "--active"
        ]

        running: false

        stdout: SplitParser {
            onRead: data => {
                let fields = root.splitNmcli(data.trim())

                if (fields.length < 2 ||
                    fields[1] !== "802-11-wireless")
                    return

                root.activeConnectionId = fields[0]

                details.command = [
                    "nmcli", "-t", "-e", "yes",
                    "-f", "IP4.ADDRESS,IP4.GATEWAY,IP4.DNS",
                    "connection", "show",
                    "id", root.activeConnectionId
                ]

                root.runProcess(details)
            }
        }
    }

    Process {
        id: details

        running: false

        stdout: SplitParser {
            onRead: data => {
                let fields = root.splitNmcli(data.trim())

                if (fields.length < 2)
                    return

                let key = fields[0]
                let value = fields.slice(1).join(":")

                if (key.startsWith("IP4.ADDRESS")) {
                    root.ipAddress = value
                } else if (key === "IP4.GATEWAY") {
                    root.gateway = value
                } else if (key.startsWith("IP4.DNS")) {
                    root.dns = root.dns
                        ? root.dns + ", " + value
                        : value
                }
            }
        }
    }

    Process {
        id: activeSsid

        command: [
            "nmcli", "-t", "-e", "yes",
            "-f", "IN-USE,SSID",
            "device", "wifi", "list"
        ]

        running: false

        stdout: SplitParser {
            onRead: data => {
                let fields = root.splitNmcli(data.trim())

                if (fields.length >= 2 && fields[0] === "*") {
                    root.activeConnection = fields[1]
                    root.selectedSsid = fields[1]
                }
            }
        }
    }

    // ─────────────────────────────────
    // Wi-Fi scan
    // ─────────────────────────────────

    Process {
        id: wifiScan

        command: [
            "nmcli", "-t", "-e", "yes",
            "-f", "IN-USE,SSID,BSSID,SECURITY,SIGNAL",
            "device", "wifi", "list", "--rescan", "yes"
        ]

        running: false

        stdout: SplitParser {
            onRead: data => {
                let fields = root.splitNmcli(data.trim())

                if (fields.length < 5 || !fields[1])
                    return

                let network = {
                    inUse: fields[0] === "*",
                    ssid: fields[1],
                    bssid: fields[2],
                    security: fields[3],
                    signal: parseInt(fields[4]) || 0,
                    saved: false,
                    savedProfile: ""
                }

                let updated = root.networks.slice()
                let found = false

                for (let i = 0; i < updated.length; i++) {
                    if (updated[i].bssid === network.bssid) {
                        updated[i] = network
                        found = true
                        break
                    }
                }

                if (!found)
                    updated.push(network)

                root.networks = updated

                if (network.inUse) {
                    root.activeConnection = network.ssid
                    root.selectedSsid = network.ssid
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            root.scanning = false

            if (exitCode !== 0)
                return

            root.networks = root.networks.slice().sort((a, b) => {
                if (a.inUse !== b.inUse)
                    return a.inUse ? -1 : 1

                return b.signal - a.signal
            })

            root.runProcess(savedProfiles)
        }
    }

    // ─────────────────────────────────
    // Saved connection profiles
    // ─────────────────────────────────

    Process {
        id: savedProfiles

        command: [
            "nmcli", "-t", "-e", "yes",
            "-f", "NAME,TYPE,802-11-wireless.ssid",
            "connection", "show"
        ]

        running: false

        stdout: SplitParser {
            onRead: data => {
                let fields = root.splitNmcli(data.trim())

                if (fields.length < 3 ||
                    fields[1] !== "802-11-wireless")
                    return

                let profile = fields[0]
                let ssid = fields.slice(2).join(":")

                let updated = root.networks.slice()

                for (let i = 0; i < updated.length; i++) {
                    if (updated[i].ssid === ssid) {
                        updated[i].saved = true
                        updated[i].savedProfile = profile
                    }
                }

                root.networks = updated
            }
        }
    }

    Process {
        id: profilePassword

        running: false

        stderr: SplitParser {
            onRead: data => {
                root.wifiError += data
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.passwordDialogOpen = true
                root.message = root.wifiError.trim()
                    || "Failed to update credentials"

                root.wifiError = ""
                return
            }

            root.wifiError = ""
            root.wifiActionMode = "saved-update-connect"

            wifiAction.command = [
                "nmcli", "--wait", "20",
                "connection", "up",
                "id", root.pendingProfile
            ]

            root.message = "Connecting with updated credentials..."

            root.runProcess(wifiAction)
        }
    }

    Process {
        id: profileLookup

        running: false

        stdout: SplitParser {
            onRead: data => {
                let fields = root.splitNmcli(data.trim())

                if (fields.length < 3)
                    return

                // Format: NAME:UUID:TYPE
                if (fields[2] !== "802-11-wireless")
                    return

                root.profileCandidates.push({
                    name: fields[0],
                    uuid: fields[1]
                })
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.message = "Unable to list saved connections"
                root.wifiActionMode = ""
                return
            }

            root.profileIndex = 0
            root.tryNextProfile()
        }
    }

    Process {
        id: profileSsidLookup

        running: false

        stdout: SplitParser {
            onRead: data => {
                root.profileSsidValue += data.trim()
            }
        }

        onExited: (exitCode, exitStatus) => {
            let candidate = root.profileCandidates[root.profileIndex]

            if (
                exitCode === 0 &&
                root.profileSsidValue === root.pendingSsid
            ) {
                // Profile ditemukan. Coba koneksi menggunakan kredensial tersimpan.
                root.pendingProfile = candidate.name
                root.wifiError = ""
                root.wifiActionMode = "saved-attempt"

                wifiAction.command = [
                    "nmcli", "--wait", "20",
                    "connection", "up",
                    "uuid", candidate.uuid
                ]

                root.message = "Trying saved credentials..."
                root.runProcess(wifiAction)
                return
            }

            // Profile ini bukan untuk SSID yang dicari.
            root.profileIndex++
            root.tryNextProfile()
        }
    }

    // ─────────────────────────────────
    // Wi-Fi actions
    // ─────────────────────────────────

    Process {
        id: radioToggle

        running: false

        onExited: {
            root.message = ""
            root.refresh()
        }
    }

    Process {
        id: wifiAction

        running: false

        stderr: SplitParser {
            onRead: data => {
                root.wifiError += data
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {

                let authenticationRequired =
                    /secrets were required|no agents were available|password.*required|802-11-wireless-security\.psk/i
                    .test(root.wifiError)

                // Saved profile exists, but NetworkManager needs credentials.
                if (
                    (
                        root.wifiActionMode === "saved-attempt"
                        || root.wifiActionMode === "saved-update-connect"
                        || root.wifiActionMode === "connect-new"
                    )
                    && authenticationRequired
                ) {
                    root.password = ""
                    root.passwordDialogOpen = true

                    root.message = "Authentication required for " + root.pendingSsid
                    return
                }

                // Other failures should NOT request a password.
                root.message = root.wifiError.trim()
                    || "Connection failed (exit code " + exitCode + ")"

                root.wifiActionMode = ""
                root.wifiError = ""

                return
            }

            root.password = ""
            root.passwordDialogOpen = false
            root.wifiActionMode = ""
            root.wifiError = ""
            root.pendingProfile = ""

            root.message = "Connected successfully"

            root.refresh()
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
            text: "󰖩"
            font.pixelSize: 16

            color: root.wifiEnabled
                ? Colors.textPrimary
                : Colors.textSecondary
        }

        Text {
            text: "Wi-Fi"

            color: Colors.textPrimary
            font.pixelSize: 10
            font.bold: true
        }

        Text {
            text: root.wifiEnabled
                ? (root.activeConnection || "Enabled")
                : "Disabled"

            color: Colors.textSecondary
            font.pixelSize: 9

            width: 85
            elide: Text.ElideRight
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

                if (root.expanded && root.wifiEnabled)
                    root.scan()
            }
        }
    }

    // ─────────────────────────────────
    // Wi-Fi popup
    // ─────────────────────────────────

    PopupWindow {
        id: wifiPopup

        // Anchor langsung ke WifiTile.
        anchor.item: root
        anchor.edges: Edges.Right | Edges.Top
        anchor.gravity: Edges.Right | Edges.Top
        anchor.margins.left: 12

        visible: root.expanded

        width: 360
        height: wifiPopupContent.implicitHeight + 24

        color: "transparent"

        Rectangle {
            anchors.fill: parent

            radius: 16
            color: Colors.panelBg

            border.width: 1
            border.color: Colors.panelBorder

            Column {
                id: wifiPopupContent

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
                        text: "Wi-Fi Networks"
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

                // Disabled state
                Text {
                    visible: !root.wifiEnabled

                    text: "Wi-Fi is disabled."
                    color: Colors.textSecondary
                    font.pixelSize: 11
                }

                // Empty state
                Text {
                    visible: root.wifiEnabled
                        && !root.scanning
                        && root.networks.length === 0

                    text: "No networks found."
                    color: Colors.textSecondary
                    font.pixelSize: 11
                }

                // Network list
                ListView {
                    id: wifiList

                    width: parent.width

                    height: root.wifiEnabled
                        ? Math.min(contentHeight, 180)
                        : 0

                    clip: true
                    spacing: 5

                    model: root.networks

                    delegate: Rectangle {
                        required property var modelData

                        width: ListView.view.width
                        height: 53

                        radius: 9

                        color: modelData.ssid === root.activeConnection
                            ? Colors.accentDim
                            : root.selectedSsid === modelData.ssid
                                ? Colors.surface
                                : Colors.panelBg

                        border.width: 1

                        border.color: modelData.ssid === root.activeConnection
                            ? Colors.accent
                            : root.selectedSsid === modelData.ssid
                                ? Colors.panelBorder
                                : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: 120 }
                        }

                        Row {
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 10
                            }

                            spacing: 9

                            Text {
                                text: modelData.inUse ? "󰤨" : "󰤯"

                                color: modelData.inUse
                                    ? Colors.accent
                                    : Colors.textSecondary

                                font.pixelSize: 16

                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter

                                width: parent.width - 65

                                spacing: 4

                                Text {
                                    text: modelData.ssid

                                    color: modelData.inUse
                                        ? Colors.accent
                                        : Colors.textPrimary

                                    font.pixelSize: 11
                                    font.bold: modelData.inUse

                                    elide: Text.ElideRight
                                    width: parent.width
                                }

                                Row {
                                    spacing: 5

                                    Item {
                                        width: 26
                                        height: 15

                                        Row {
                                            anchors {
                                                left: parent.left
                                                bottom: parent.bottom
                                            }

                                            spacing: 2

                                            Repeater {
                                                model: 4

                                                Item {
                                                    required property int index

                                                    width: 4
                                                    height: 15

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom

                                                        width: parent.width
                                                        height: 4 + (index * 3)

                                                        radius: 1

                                                        color: index < root.signalLevel(modelData.signal)
                                                            ? root.signalColor(modelData.signal)
                                                            : Colors.border
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        text: root.signalStatus(modelData.signal)

                                        color: root.signalColor(modelData.signal)
                                        font.pixelSize: 9

                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }

                            Text {
                                visible: modelData.inUse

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
                                root.selectedSsid = modelData.ssid
                                root.password = ""
                                root.message = ""
                            }
                        }
                    }
                }

                // Selected network details
                Column {
                    width: parent.width
                    spacing: 8

                    visible: root.selectedSsid !== ""

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Colors.panelBorder
                    }

                    Text {
                        text: root.selectedSsid

                        color: Colors.textPrimary
                        font.pixelSize: 12
                        font.bold: true

                        width: parent.width
                        elide: Text.ElideRight
                    }

                    Text {
                        text: {
                            let network = root.getNetwork(root.selectedSsid)

                            if (!network)
                                return "Network details"

                            return (network.security || "Open")
                                + "  ·  "
                                + network.bssid
                        }

                        color: Colors.textSecondary
                        font.pixelSize: 9
                    }

                    // Connected network information
                    Column {
                        width: parent.width
                        spacing: 7

                        visible: root.selectedSsid === root.activeConnection
                            && root.activeConnection !== ""

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Colors.panelBorder
                        }

                        Text {
                            text: "CONNECTION DETAILS"
                            color: Colors.textSecondary
                            font.pixelSize: 9
                            font.bold: true
                        }

                        Column {
                            spacing: 2

                            Text {
                                text: "IPv4 Address"
                                color: Colors.textSecondary
                                font.pixelSize: 9
                            }

                            Text {
                                text: root.ipAddress || "Loading..."
                                color: Colors.textPrimary
                                font.pixelSize: 10
                                font.family: "monospace"
                            }
                        }

                        Column {
                            spacing: 2

                            Text {
                                text: "Gateway"
                                color: Colors.textSecondary
                                font.pixelSize: 9
                            }

                            Text {
                                text: root.gateway || "Loading..."
                                color: Colors.textPrimary
                                font.pixelSize: 10
                                font.family: "monospace"
                            }
                        }

                        Column {
                            spacing: 2

                            Text {
                                text: "DNS Servers"
                                color: Colors.textSecondary
                                font.pixelSize: 9
                            }

                            Text {
                                text: root.dns || "Loading..."
                                color: Colors.textPrimary
                                font.pixelSize: 10
                                font.family: "monospace"
                                wrapMode: Text.Wrap
                                width: parent.width
                            }
                        }
                    }

                    // Action buttons
                    Row {
                        spacing: 7

                        Rectangle {
                            width: 100
                            height: 31

                            radius: 8
                            color: Colors.accentDim

                            Text {
                                anchors.centerIn: parent

                                text: root.selectedSsid === root.activeConnection
                                    ? "Disconnect"
                                    : "Connect"

                                color: Colors.textPrimary
                                font.pixelSize: 10
                                font.bold: true
                            }

                            MouseArea {
                                anchors.fill: parent

                                cursorShape: Qt.PointingHandCursor

                                onClicked: {
                                    if (root.selectedSsid === root.activeConnection) {
                                        root.disconnect()
                                    } else {
                                        root.connect(root.selectedSsid)
                                    }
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

                            Text {
                                anchors.centerIn: parent

                                text: "Forget"

                                color: Colors.textSecondary
                                font.pixelSize: 10
                            }

                            MouseArea {
                                anchors.fill: parent

                                cursorShape: Qt.PointingHandCursor

                                onClicked: root.forget(root.selectedSsid)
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
            }
        }
    }

    PopupWindow {
        id: passwordPopup

        anchor.item: root
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: Edges.Top | Edges.Left

        anchor.rect: Qt.rect(
            (root.Window.width - width) / 2,
            (root.Window.height - height) / 2,
            width,
            height
        )

        visible: root.passwordDialogOpen

        width: 300
        height: 165

        color: "transparent"

        Rectangle {
            anchors.fill: parent

            radius: 14
            color: Colors.panelBg

            border.width: 1
            border.color: Colors.panelBorder

            Column {
                anchors {
                    fill: parent
                    margins: 14
                }

                spacing: 11

                Text {
                    text: "Enter Wi-Fi Password"

                    color: Colors.textPrimary
                    font.pixelSize: 13
                    font.bold: true
                }

                Text {
                    text: "Enter password for " + root.pendingSsid

                    color: Colors.textSecondary
                    font.pixelSize: 10

                    width: parent.width
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: parent.width
                    height: 34

                    radius: 8
                    color: Colors.surface

                    border.width: 1
                    border.color: Colors.panelBorder

                    TextInput {
                        id: passwordInput

                        anchors {
                            fill: parent
                            leftMargin: 10
                            rightMargin: 10
                        }

                        verticalAlignment: TextInput.AlignVCenter

                        color: Colors.textPrimary
                        font.pixelSize: 11

                        echoMode: TextInput.Password
                        passwordCharacter: "●"

                        clip: true
                        focus: root.passwordDialogOpen

                        text: root.password

                        onTextChanged: {
                            if (root.password !== text)
                                root.password = text
                        }

                        onAccepted: root.submitPassword()

                        Text {
                            anchors.fill: parent

                            verticalAlignment: Text.AlignVCenter

                            text: "Password"
                            color: Colors.textSecondary

                            font.pixelSize: 11

                            visible: passwordInput.text.length === 0
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        width: (parent.width - 8) / 2
                        height: 30

                        radius: 7
                        color: Colors.surface

                        Text {
                            anchors.centerIn: parent

                            text: "Cancel"
                            color: Colors.textSecondary
                            font.pixelSize: 10
                        }

                        MouseArea {
                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: {
                                root.password = ""
                                root.pendingSsid = ""
                                root.passwordDialogOpen = false
                            }
                        }
                    }

                    Rectangle {
                        width: (parent.width - 8) / 2
                        height: 30

                        radius: 7
                        color: Colors.accentDim

                        Text {
                            anchors.centerIn: parent

                            text: "Connect"
                            color: Colors.textPrimary

                            font.pixelSize: 10
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent

                            cursorShape: Qt.PointingHandCursor

                            onClicked: root.submitPassword()
                        }
                    }
                }
            }
        }
    }
    Component.onCompleted: refresh()
}