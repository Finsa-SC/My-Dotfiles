
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../theme"

PanelWindow {
    id: environmentPanel

    anchors {
        left: true
        top: true
    }

    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.layer: WlrLayershell.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    implicitWidth: 300
    implicitHeight: 600

    property bool _open: false

    margins.left: _open ? 54 : -(implicitWidth + 28)
    margins.top: 8

    Behavior on margins.left {
        NumberAnimation {
            duration: 300
            easing.type: Easing.OutCubic
        }
    }

    function open() { _open = true }
    function close() { _open = false }
    function toggle() { _open = !_open }

    // Session state
    property string sessionName: ""
    property var variables: []

    property var savedSessions: []
    property bool showSessionList: false
    property string statusText: "Unsaved changes"

    // Helpers
    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'"
    }

    function validKey(key) {
        return /^[A-Za-z_][A-Za-z0-9_]*$/.test(key)
    }

    function safeFilename(name) {
        return name.trim().replace(/[^A-Za-z0-9._-]/g, "-")
    }

    function updateVariable(index, value) {
        let copy = variables.slice()

        if (index < 0 || index >= copy.length)
            return

        copy[index] = {
            key: copy[index].key,
            value: value
        }

        variables = copy
        statusText = "Unsaved changes"
    }

    function addVariable() {
        let copy = variables.slice()

        copy.push({
            key: "",
            value: ""
        })

        variables = copy
        statusText = "Unsaved changes"
    }

    function renameVariable(index, newName) {
        newName = newName.trim()

        if (!validKey(newName)) {
            notify("Invalid name", "Use letters, numbers and underscore")
            return
        }

        let copy = variables.slice()

        if (copy.some((v, i) =>
            i !== index && v.key === newName
        )) {
            notify("Duplicate variable", newName + " already exists")
            return
        }

        copy[index] = {
            key: newName,
            value: copy[index].value
        }

        variables = copy
        statusText = "Unsaved changes"
    }

    function removeVariable(index) {
        let copy = variables.slice()
        copy.splice(index, 1)

        variables = copy
        statusText = "Unsaved changes"
    }

    // Apply environment
    function applySession() {
        let commands = []
        let dir = "$XDG_RUNTIME_DIR/pentest-session"

        commands.push("mkdir -p " + dir)

        commands.push(
            "rm -f " + dir + "/*"
        )

        let sessionValue = shellQuote(sessionName)

        commands.push(
            "printf '%s' " + sessionValue +
            " > " + dir + "/SESSION_NAME"
        )

        for (let i = 0; i < variables.length; i++) {
            let variable = variables[i]

            if (!validKey(variable.key))
                continue

            let key = variable.key
            let value = shellQuote(variable.value)

            commands.push(
                "printf '%s' " + value +
                " > " + dir + "/" + key
            )
        }

        applyProc.command = [
            "bash",
            "-c",
            commands.join(" && ")
        ]

        applyProc.running = false
        applyProc.running = true
    }

    // Save session
    function saveSession() {
        let name = sessionName.trim()

        if (!name) {
            notify("No session name", "Set a session name first")
            return
        }

        let filename = safeFilename(name)

        if (!filename) {
            notify("Invalid name", "Session name is invalid")
            return
        }

        let cleanVariables = []

        for (let i = 0; i < variables.length; i++) {
            let variable = variables[i]

            if (!validKey(variable.key)) {
                notify(
                    "Invalid variable",
                    "Check variable name at position " + (i + 1)
                )
                return
            }

            cleanVariables.push({
                key: variable.key,
                value: variable.value
            })
        }

        let obj = {
            name: name,
            variables: cleanVariables
        }

        let json = JSON.stringify(obj)

        let path =
            "$HOME/.local/share/pentest-sessions/" +
            filename + ".json"

        saveProc.command = [
            "bash",
            "-c",
            "mkdir -p \"$HOME/.local/share/pentest-sessions\" && " +
            "printf '%s' " + shellQuote(json) +
            " > \"$HOME/.local/share/pentest-sessions/" +
            filename + ".json\""
        ]

        saveProc.running = false
        saveProc.running = true

        statusText = "Saved"
        notify("Saved", name)

        refreshSessionList()
    }

    // Load session list
    function refreshSessionList() {
        savedSessions = []

        listProc.command = [
            "bash",
            "-c",
            "find \"$HOME/.local/share/pentest-sessions\" " +
            "-maxdepth 1 -type f -name '*.json' " +
            "-printf '%f\\n' 2>/dev/null | sort"
        ]

        listProc.running = false
        listProc.running = true
    }

    // Load selected session
    function loadSession(filename) {
        let path =
            "$HOME/.local/share/pentest-sessions/" + filename

        loadProc.command = [
            "bash",
            "-c",
            "cat \"$HOME/.local/share/pentest-sessions/" +
            safeFilename(filename.replace(/\.json$/, "")) +
            ".json\""
        ]
        
        loadProc.running = false
        loadProc.running = true

        showSessionList = false
    }

    function parseSession(json) {
        try {
            let obj = JSON.parse(json)

            sessionName = obj.name || ""

            let loaded = []

            // New dynamic format
            if (Array.isArray(obj.variables)) {
                loaded = obj.variables.map(v => ({
                    key: String(v.key || ""),
                    value: String(v.value || "")
                }))
            } else {
                // Legacy format compatibility
                for (let key in obj) {
                    if (key === "name")
                        continue

                    loaded.push({
                        key: key,
                        value: String(obj[key] || "")
                    })
                }
            }

            variables = loaded
            statusText = "Loaded"

            notify("Loaded", sessionName)
            applySession()

        } catch (error) {
            console.log("Environment load error:", error)
            notify("Load failed", "Invalid session JSON")
        }
    }

    // Clear current session
    function clearSession() {
        sessionName = ""
        variables = []
        statusText = "Unsaved changes"

        clearProc.command = [
            "bash",
            "-c",
            "rm -rf \"$XDG_RUNTIME_DIR/pentest-session\""
        ]

        clearProc.running = false
        clearProc.running = true

        notify("Cleared", "Environment variables removed")
    }

    function notify(title, body) {
        notifyProc.command = [
            "notify-send",
            "-a", "Environment Manager",
            "-t", "2000",
            title,
            body
        ]

        notifyProc.running = false
        notifyProc.running = true
    }

    // Processes
    Process {
        id: applyProc
        command: ["bash", "-c", "true"]
        running: false

        onExited: (code, status) => {
            if (code === 0) {
                statusText = "Applied"
                notify("Applied", sessionName || "Environment active")
            } else {
                statusText = "Apply failed"
                notify("Apply failed", "Could not apply environment")
            }
        }
    }

    Process {
        id: saveProc
        command: ["bash", "-c", "true"]
        running: false

        onExited: (code, status) => {
            if (code !== 0) {
                statusText = "Save failed"
                notify("Save failed", "Could not write session")
            }
        }
    }

    Process {
        id: clearProc
        command: ["bash", "-c", "true"]
        running: false
    }

    Process {
        id: notifyProc
        command: ["notify-send", "Environment Manager"]
        running: false
    }

    Process {
        id: listProc
        command: ["bash", "-c", "true"]
        running: false

        stdout: SplitParser {
            onRead: data => {
                let filename = data.trim()

                if (filename.length > 0)
                    environmentPanel.savedSessions =
                        environmentPanel.savedSessions.concat([filename])
            }
        }
    }

    Process {
        id: loadProc
        command: ["bash", "-c", "true"]
        running: false

        property string buffer: ""

        stdout: SplitParser {
            onRead: data => {
                loadProc.buffer += data
            }
        }

        onRunningChanged: {
            if (running)
                buffer = ""
        }

        onExited: (code, status) => {
            if (code === 0)
                environmentPanel.parseSession(buffer.trim())
            else
                environmentPanel.notify("Load failed", "Could not read session")
        }
    }

    Component.onCompleted: refreshSessionList()

    // UI
    Rectangle {
        anchors.fill: parent
        radius: 14
        color: "#24273a"
        border.color: "#363a4f"
        border.width: 1
        clip: true

        Column {
            anchors {
                fill: parent
                margins: 14
            }

            spacing: 10

            // Header
            Row {
                width: parent.width
                height: 28

                Text {
                    text: "ENVIRONMENT MANAGER"
                    font.pixelSize: 9
                    font.letterSpacing: 2
                    font.bold: true
                    color: "#8aadf4"
                    anchors.verticalCenter: parent.verticalCenter
                }

                Item {
                    width: parent.width - 190
                    height: 1
                }

                Text {
                    text: "〤"
                    font.pixelSize: 13
                    color: "#6e738d"
                    anchors.verticalCenter: parent.verticalCenter

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: environmentPanel.close()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: "#1e2030"
            }

            // Session name
            EnvironmentField {
                width: parent.width
                label: "Session Name"
                varKey: "SESSION_NAME"
                value: environmentPanel.sessionName

                onEdited: v => {
                    environmentPanel.sessionName = v
                    environmentPanel.statusText = "Unsaved changes"
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: "#1e2030"
            }

            // Variables
            Flickable {
                id: variableScroll

                width: parent.width
                height: 330

                contentHeight: variableColumn.implicitHeight
                clip: true

                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: variableColumn

                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: environmentPanel.variables

                        delegate: EnvironmentField {
                            required property int index
                            required property var modelData

                            width: variableColumn.width

                            varKey: modelData.key
                            label: modelData.key
                            value: modelData.value

                            nameEditing: modelData.key.length === 0

                            onEdited: v => {
                                environmentPanel.updateVariable(index, v)
                            }

                            onRenameRequested: name => {
                                environmentPanel.renameVariable(index, name)
                            }

                            onRemoveRequested: {
                                environmentPanel.removeVariable(index)
                            }
                        }
                    }

                    // Add variable
                    Rectangle {
                        width: parent.width
                        height: 28
                        radius: 6
                        color: "#1e2030"
                        border.color: "#363a4f"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "+ Add Environment Variable"
                            font.pixelSize: 9
                            color: "#8aadf4"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                environmentPanel.addVariable()
                                variableScroll.contentY =
                                    variableScroll.contentHeight
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: "#1e2030"
            }

            // Status
            Text {
                width: parent.width
                text: environmentPanel.variables.length +
                    " variables  •  " + environmentPanel.statusText

                font.pixelSize: 8
                color: "#6e738d"
                elide: Text.ElideRight
            }

            // Actions
            Row {
                width: parent.width
                spacing: 6

                Rectangle {
                    width: 68
                    height: 28
                    radius: 8
                    color: environmentPanel.showSessionList
                        ? "#363a4f" : "#1e2030"
                    border.color: "#363a4f"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Load ▾"
                        font.pixelSize: 10
                        color: "#8aadf4"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            environmentPanel.showSessionList =
                                !environmentPanel.showSessionList

                            environmentPanel.refreshSessionList()
                        }
                    }
                }

                Rectangle {
                    width: 58
                    height: 28
                    radius: 8
                    color: "#1e2030"
                    border.color: "#363a4f"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Save"
                        font.pixelSize: 10
                        color: "#a6da95"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: environmentPanel.saveSession()
                    }
                }

                Rectangle {
                    width: 66
                    height: 28
                    radius: 8
                    color: "#8aadf4"

                    Text {
                        anchors.centerIn: parent
                        text: "▶ Apply"
                        font.pixelSize: 10
                        font.bold: true
                        color: "#24273a"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: environmentPanel.applySession()
                    }
                }

                Rectangle {
                    width: 42
                    height: 28
                    radius: 8
                    color: "#1e2030"
                    border.color: "#363a4f"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Clear"
                        font.pixelSize: 9
                        color: "#ed8796"
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: environmentPanel.clearSession()
                    }
                }
            }

            // Load dropdown
            Rectangle {
                width: parent.width

                visible: environmentPanel.showSessionList

                height: visible
                    ? Math.min(
                        Math.max(environmentPanel.savedSessions.length, 1) * 30,
                        120
                    )
                    : 0

                color: "#1e2030"
                radius: 8
                border.color: "#363a4f"
                border.width: 1
                clip: true

                Flickable {
                    anchors.fill: parent
                    contentHeight: sessionList.implicitHeight
                    clip: true

                    Column {
                        id: sessionList
                        width: parent.width

                        Repeater {
                            model: environmentPanel.savedSessions

                            delegate: Rectangle {
                                required property string modelData

                                width: sessionList.width
                                height: 30

                                color: sessionHover.containsMouse
                                    ? "#363a4f" : "transparent"

                                Text {
                                    anchors {
                                        left: parent.left
                                        leftMargin: 10
                                        verticalCenter: parent.verticalCenter
                                    }

                                    text: modelData
                                        .replace(".json", "")
                                        .replace(/-/g, " ")

                                    font.pixelSize: 10
                                    color: "#cad3f5"
                                }

                                MouseArea {
                                    id: sessionHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: {
                                        environmentPanel.loadSession(modelData)
                                    }
                                }
                            }
                        }

                        Text {
                            visible:
                                environmentPanel.savedSessions.length === 0

                            text: "No saved sessions"
                            font.pixelSize: 9
                            color: "#6e738d"
                            leftPadding: 10
                            topPadding: 8
                        }
                    }
                }
            }
        }
    }
}
