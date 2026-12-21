
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt.labs.settings
import "../theme"

PanelWindow {
    id: appDrawer

    exclusiveZone: 0
    implicitWidth: Quickshell.screens[0].width * 0.3 + 333
    color: "transparent"
    visible: !State.expoMode && false

    WlrLayershell.keyboardFocus: visible
        ? WlrKeyboardFocus.OnDemand
        : WlrKeyboardFocus.None

    anchors {
        top: true
        left: true
        bottom: true
    }

    margins { left: 48 }

    HyprlandFocusGrab {
        windows: [appDrawer]
        active: appDrawer.visible
    }

    // Application state
    property bool isOpen: false
    property string searchText: ""

    property var desktopApps: []
    property var webApps: []
    property var allApps: []

    property var pinnedApps: [
        "kitty",
        "zen-browser",
        "dolphin",
        "code"
    ]

    property int selectedIndex: 0
    property int appColumns: 4

    readonly property var filteredApps: allApps.filter(app =>
        searchText === "" ||
        app.name.toLowerCase().includes(searchText.toLowerCase())
    )

    readonly property var pinnedVisibleApps: searchText === ""
        ? pinnedApps.map(id => findApp(id)).filter(app => app !== null)
        : []

    readonly property int pinnedCount: pinnedVisibleApps.length

    readonly property int navigationCount:
        pinnedCount + filteredApps.length

    property real slideOffset: -implicitWidth

    // Persistent configuration
    Settings {
        id: drawerSettings
        category: "FinAppDrawer"

        property string pinnedJson:
            '["kitty","zen-browser","dolphin","code"]'

        property string webAppsJson: "[]"
    }

    // --------------------------------
    // Application management
    // --------------------------------

    function rebuildApps() {
        allApps = desktopApps.concat(webApps)
    }

    function findApp(id) {
        return allApps.find(app =>
            app.id === id ||
            app.name.toLowerCase() === String(id).toLowerCase() ||
            app.exec === id ||
            app.name.toLowerCase()
                .replace(/[^a-z0-9]+/g, "-")
                .replace(/^-|-$/g, "") === String(id).toLowerCase()
        ) ?? null
    }

    function normalizePinned() {
        const normalized = []

        for (const oldId of pinnedApps) {
            const app = findApp(oldId)

            if (app && !normalized.includes(app.id))
                normalized.push(app.id)
        }

        pinnedApps = normalized
        savePinned()
    }

    function isPinned(app) {
        return pinnedApps.includes(app.id)
    }

    function togglePin(app) {
        if (!app)
            return

        let updated = pinnedApps.slice()
        const index = updated.indexOf(app.id)

        if (index >= 0)
            updated.splice(index, 1)
        else
            updated.push(app.id)

        // No duplicate application IDs
        pinnedApps = [...new Set(updated)]

        savePinned()
    }

    function savePinned() {
        drawerSettings.pinnedJson = JSON.stringify(pinnedApps)
    }

    function saveWebApps() {
        drawerSettings.webAppsJson = JSON.stringify(webApps)
    }

    function deleteWebApp(app) {
        if (!app || app.type !== "web")
            return

        webApps = webApps.filter(item => item.id !== app.id)

        // Hapus juga dari pinned jika sebelumnya dipin
        pinnedApps = pinnedApps.filter(id => id !== app.id)

        rebuildApps()
        saveWebApps()
        savePinned()

        // Perbaiki posisi keyboard selection
        selectedIndex = navigationCount > 0
            ? Math.min(selectedIndex, navigationCount - 1)
            : -1
    }

    function loadSettings() {
        try {
            const savedPins = JSON.parse(drawerSettings.pinnedJson)
            const savedWebApps = JSON.parse(drawerSettings.webAppsJson)

            if (Array.isArray(savedPins))
                pinnedApps = [...new Set(savedPins)]

            if (Array.isArray(savedWebApps))
                webApps = savedWebApps.filter(app =>
                    app.id && app.name && app.url
                )

        } catch (error) {
            console.warn("AppDrawer: settings error:", error)
        }

        rebuildApps()
    }

    // --------------------------------
    // Web applications
    // --------------------------------

    function addWebApp(name, url, customIcon) {
        name = name.trim()
        url = url.trim()
        customIcon = customIcon.trim()

        if (!name || !url) {
            console.warn("AppDrawer: name and URL are required")
            return false
        }

        if (!/^https?:\/\/[^ ]+$/i.test(url)) {
            console.warn("AppDrawer: invalid URL")
            return false
        }

        if (webApps.some(app => app.url === url)) {
            console.warn("AppDrawer: website already exists")
            return false
        }

        const origin = url.match(/^https?:\/\/[^/]+/i)?.[0] ?? ""

        const app = {
            id: "web:" + url,
            name: name,
            icon: "",
            iconSource: customIcon || (
                "https://www.google.com/s2/favicons?domain_url=" +
                encodeURIComponent(origin) + "&sz=128"
            ),
            iconFallbackSource: origin + "/favicon.ico",
            exec: "",
            url: url,
            type: "web"
        }

        webApps = webApps.concat([app])

        rebuildApps()
        saveWebApps()

        return true
    }

    function launchApp(app) {
        if (!app)
            return

        if (app.type === "web") {
            Quickshell.execDetached(["xdg-open", app.url])
        } else if (app.exec) {
            Quickshell.execDetached(["sh", "-c", app.exec])
        } else {
            return
        }

        close()
    }

    // --------------------------------
    // Keyboard navigation
    // --------------------------------

    function moveSelection(offset) {
        if (navigationCount === 0) {
            selectedIndex = -1
            return
        }

        const next = selectedIndex < 0
            ? 0
            : selectedIndex + offset

        selectedIndex = Math.max(
            0,
            Math.min(next, navigationCount - 1)
        )
    }

    function launchSelectedApp() {
        if (selectedIndex < 0 ||
            selectedIndex >= navigationCount)
            return

        // Selection is inside Pinned
        if (selectedIndex < pinnedCount) {
            launchApp(pinnedVisibleApps[selectedIndex])
            return
        }

        // Selection is inside All Apps
        const appIndex = selectedIndex - pinnedCount

        launchApp(filteredApps[appIndex])
    }

    // --------------------------------
    // Automatic scrolling
    // --------------------------------

    function ensureSelectedVisible() {
        if (selectedIndex < 0 ||
            selectedIndex >= navigationCount)
            return

        // Pinned Apps are outside the Flickable.
        // They are already visible, so no scrolling is needed.
        if (selectedIndex < pinnedCount)
            return

        const appIndex = selectedIndex - pinnedCount

        const itemWidth =
            (Quickshell.screens[0].width * 0.3 - 48) / 4

        const cellHeight = itemWidth + 32

        const row = Math.floor(appIndex / appColumns)
        const top = row * cellHeight
        const bottom = top + cellHeight

        if (top < appFlickable.contentY) {
            appFlickable.contentY = top
        } else if (bottom >
                   appFlickable.contentY + appFlickable.height) {
            appFlickable.contentY = bottom - appFlickable.height
        }
    }

    onSelectedIndexChanged: Qt.callLater(ensureSelectedVisible)

    // --------------------------------
    // Drawer animation
    // --------------------------------

    NumberAnimation on slideOffset {
        id: slideIn
        to: 0
        duration: 300
        easing.type: Easing.OutQuart
        running: false
    }

    NumberAnimation on slideOffset {
        id: slideOut
        to: -(Quickshell.screens[0].width * 0.3 + 300)
        duration: 250
        easing.type: Easing.InQuart
        running: false

        onFinished: appDrawer.visible = false
    }

    function open() {
        isOpen = true
        searchInput.clear()

        selectedIndex = filteredApps.length > 0 ? 0 : -1
        appFlickable.contentY = 0

        slideOffset = -(Quickshell.screens[0].width * 0.3 + 300)
        visible = true
        slideIn.running = true

        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    function close() {
        isOpen = false
        slideOut.running = true
    }

    Component.onCompleted: loadSettings()

    // --------------------------------
    // Desktop application loader
    // --------------------------------

    Process {
        id: appListProc

        command: ["bash", "-c",
            "for f in /usr/share/applications/*.desktop; do name=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2); icon=$(grep -m1 '^Icon=' \"$f\" | cut -d= -f2); exec=$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2 | sed 's/ .*//'); nodisplay=$(grep -m1 '^NoDisplay=' \"$f\" | cut -d= -f2); if [ -n \"$name\" ] && [ -n \"$exec\" ] && [ \"$nodisplay\" != \"true\" ]; then echo \"$name|$icon|$exec\"; fi; done | sort"
        ]

        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                appDrawer.desktopApps = text.trim().split("\n")
                    .filter(a => a.length > 0)
                    .map(a => {
                        const parts = a.split("|")

                        return {
                            id: "desktop:" + parts[2],
                            name: parts[0],
                            icon: parts[1],
                            iconSource: "",
                            iconFallbackSource: "",
                            exec: parts[2],
                            type: "desktop"
                        }
                    })

                appDrawer.rebuildApps()
                appDrawer.normalizePinned()

                appDrawer.selectedIndex =
                    appDrawer.filteredApps.length > 0 ? 0 : -1
            }
        }
    }

    // --------------------------------
    // Add Web App popup
    // --------------------------------

    Popup {
        id: addWebDialog

        parent: Overlay.overlay
        anchors.centerIn: parent

        width: 370
        height: 360

        modal: true
        focus: true

        closePolicy:
            Popup.CloseOnEscape | Popup.CloseOnPressOutside

        padding: 0

        background: Rectangle {
            radius: 16
            color: Colors.bg
            border.width: 1
            border.color: Colors.border
        }

        contentItem: ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            // Header
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 3

                    Text {
                        text: "Add Web App"
                        font.pixelSize: 18
                        font.bold: true
                        color: Colors.textPrimary
                    }

                    Text {
                        text: "Create a shortcut to your website"
                        font.pixelSize: 11
                        color: Colors.textSecondary
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "✕"
                    color: Colors.textSecondary
                    font.pixelSize: 16

                    MouseArea {
                        anchors.fill: parent
                        onClicked: addWebDialog.close()
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Colors.border
            }

            // Name
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "APPLICATION NAME"
                    color: Colors.textSecondary
                    font.pixelSize: 10
                    font.bold: true
                }

                TextField {
                    id: webNameInput

                    Layout.fillWidth: true
                    color: Colors.textPrimary
                    font.pixelSize: 12
                    placeholderText: "e.g. GitHub"
                    placeholderTextColor: Colors.textSecondary
                    leftPadding: 12
                    rightPadding: 12

                    background: Rectangle {
                        radius: 8
                        color: Colors.surface
                        border.width: webNameInput.activeFocus ? 1 : 0
                        border.color: Colors.mauve
                    }
                }
            }

            // URL
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "WEBSITE URL"
                    color: Colors.textSecondary
                    font.pixelSize: 10
                    font.bold: true
                }

                TextField {
                    id: webUrlInput

                    Layout.fillWidth: true
                    color: Colors.textPrimary
                    font.pixelSize: 12
                    placeholderText: "https://example.com"
                    placeholderTextColor: Colors.textSecondary
                    leftPadding: 12
                    rightPadding: 12

                    background: Rectangle {
                        radius: 8
                        color: Colors.surface
                        border.width: webUrlInput.activeFocus ? 1 : 0
                        border.color: Colors.mauve
                    }
                }
            }

            // Icon URL
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "CUSTOM ICON URL"
                    color: Colors.textSecondary
                    font.pixelSize: 10
                    font.bold: true
                }

                TextField {
                    id: webIconInput

                    Layout.fillWidth: true
                    color: Colors.textPrimary
                    font.pixelSize: 12
                    placeholderText: "Optional"
                    placeholderTextColor: Colors.textSecondary
                    leftPadding: 12
                    rightPadding: 12

                    background: Rectangle {
                        radius: 8
                        color: Colors.surface
                        border.width: webIconInput.activeFocus ? 1 : 0
                        border.color: Colors.mauve
                    }
                }
            }

            Text {
                text: "Leave empty to automatically retrieve a high-resolution favicon."
                color: Colors.textSecondary
                font.pixelSize: 10
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            Item { Layout.fillHeight: true }

            // Actions
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Item { Layout.fillWidth: true }

                Button {
                    text: "Cancel"

                    onClicked: addWebDialog.close()

                    background: Rectangle {
                        radius: 8
                        color: parent.hovered
                            ? Colors.border
                            : Colors.surface
                    }

                    contentItem: Text {
                        text: parent.text
                        color: Colors.textPrimary
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Button {
                    text: "Add Application"

                    onClicked: {
                        if (appDrawer.addWebApp(
                            webNameInput.text,
                            webUrlInput.text,
                            webIconInput.text
                        )) {
                            addWebDialog.close()
                            webNameInput.clear()
                            webUrlInput.clear()
                            webIconInput.clear()
                        }
                    }

                    background: Rectangle {
                        radius: 8
                        color: parent.hovered
                            ? Colors.mauve
                            : Colors.accent
                    }

                    contentItem: Text {
                        text: parent.text
                        color: Colors.bg
                        font.pixelSize: 11
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }

    // --------------------------------
    // Main container
    // --------------------------------
    Item {
        id: container

        enabled: appDrawer.visible
        x: appDrawer.slideOffset
        height: parent.height
        width: drawerRect.width + image.width

        Keys.onEscapePressed: appDrawer.close()

        // BACKGROUND IMAGE
        Image {
            id: image

            // Ukuran gambar
            width: 700
            height: parent.height * 1.15

            // Posisi gambar
            x: drawerRect.width - 280
            y: 40

            fillMode: Image.PreserveAspectFit

            source: "file://" + Quickshell.env("HOME") +
                "/.config/assets/wonder.png"
        }

        Rectangle {
            id: drawerRect

            width: Quickshell.screens[0].width * 0.3
            height: parent.height

            color: "#dd24273a"
            border.color: Colors.panelBorder
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                // Search
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38

                    radius: 10

                    color: Colors.surface

                    border.color: searchInput.activeFocus
                        ? Colors.mauve
                        : Colors.border

                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10

                        spacing: 8

                        Text {
                            text: "⌕"

                            font.pixelSize: 18
                            color: Colors.textSecondary

                            Layout.preferredWidth: 20
                            Layout.alignment: Qt.AlignVCenter

                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        TextField {
                            id: searchInput

                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            Layout.alignment: Qt.AlignVCenter

                            color: Colors.textPrimary

                            font.pixelSize: 12

                            verticalAlignment: TextInput.AlignVCenter

                            leftPadding: 0
                            rightPadding: 0
                            topPadding: 0
                            bottomPadding: 0

                            placeholderText: "Search apps..."
                            placeholderTextColor: Colors.textSecondary

                            background: null

                            Keys.priority: Keys.BeforeItem

                            onTextChanged: {
                                appDrawer.searchText = text

                                appDrawer.selectedIndex =
                                    appDrawer.navigationCount > 0 ? 0 : -1

                                appFlickable.contentY = 0
                            }

                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                    case Qt.Key_Left:
                                        appDrawer.moveSelection(-1)
                                        event.accepted = true
                                        break

                                    case Qt.Key_Right:
                                        appDrawer.moveSelection(1)
                                        event.accepted = true
                                        break

                                    case Qt.Key_Up:
                                        appDrawer.moveSelection(-4)
                                        event.accepted = true
                                        break

                                    case Qt.Key_Down:
                                        appDrawer.moveSelection(4)
                                        event.accepted = true
                                        break

                                    case Qt.Key_Return:
                                    case Qt.Key_Enter:
                                        appDrawer.launchSelectedApp()
                                        event.accepted = true
                                        break

                                    case Qt.Key_Escape:
                                        appDrawer.close()
                                        event.accepted = true
                                        break
                                }
                            }
                        }
                    }
                }

                // Add Web App
                Button {
                    Layout.fillWidth: true
                    text: "+  Add Web App"

                    onClicked: addWebDialog.open()

                    background: Rectangle {
                        radius: 8
                        color: parent.hovered
                            ? Colors.border
                            : Colors.surface

                        border.color: Colors.border
                        border.width: 1
                    }

                    contentItem: Text {
                        text: parent.text
                        color: Colors.mauve
                        font.pixelSize: 11
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                // Pinned
                Text {
                    text: "Pinned"
                    font.pixelSize: 10
                    font.bold: true
                    color: Colors.textSecondary
                    visible: searchText === ""
                }

                Grid {
                    columns: 4
                    spacing: 8

                    visible: searchText === ""
                    Layout.fillWidth: true

                    Repeater {
                        model: appDrawer.pinnedVisibleApps

                        delegate: AppItem {
                            appName: modelData.name
                            appIcon: modelData.icon
                            iconSource: modelData.iconSource
                            iconFallbackSource: modelData.iconFallbackSource

                            appType: modelData.type
                            onDeleteRequested: appDrawer.deleteWebApp(modelData)

                            pinned: true
                            selected: index === appDrawer.selectedIndex

                            itemWidth:
                                (Quickshell.screens[0].width * 0.3 - 48) / 4

                            onActivated: appDrawer.launchApp(modelData)
                            onPinToggled: appDrawer.togglePin(modelData)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Colors.border
                    visible: searchText === ""
                }

                Text {
                    text: searchText === "" ? "All Apps" : "Results"
                    font.pixelSize: 10
                    font.bold: true
                    color: Colors.textSecondary
                }

                // Application grid
                Flickable {
                    id: appFlickable

                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    contentWidth: width
                    contentHeight: appGrid.height

                    Grid {
                        id: appGrid

                        width: appFlickable.width
                        columns: appDrawer.appColumns
                        spacing: 8

                        Repeater {
                            model: appDrawer.filteredApps

                            delegate: AppItem {
                                appName: modelData.name
                                appIcon: modelData.icon
                                iconSource: modelData.iconSource
                                iconFallbackSource: modelData.iconFallbackSource

                                appType: modelData.type
                                onDeleteRequested: appDrawer.deleteWebApp(modelData)

                                pinned: appDrawer.isPinned(modelData)
                                selected: index + appDrawer.pinnedCount
                                    === appDrawer.selectedIndex

                                itemWidth: (Quickshell.screens[0].width * 0.3 - 48) / 4

                                onActivated: appDrawer.launchApp(modelData)
                                onPinToggled: appDrawer.togglePin(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
