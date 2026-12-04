
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import Quickshell.Services.Notifications

PanelWindow {
    id: notifWindow

    anchors {
        top: true
        left: true
        right: true
    }

    exclusiveZone: 0
    color: "transparent"

    readonly property int cardHeight: 80
    readonly property int topMarginVal: 20
    readonly property int maxVisible: 3
    readonly property int cardWidth: 420

    readonly property string dataDir:
        (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share"))
        + "/quickshell/notifications"

    readonly property string historyPath:
        dataDir + "/history.json"

    property var pendingQueue: []
    property int nextUid: 0

    // Notification history
    property var historyEntries: []
    property var pendingHistoryWrites: []
    property bool historyLoaded: false

    implicitHeight: activeModel.count > 0
        ? topMarginVal + activeModel.count * cardHeight + 20
        : 0

    ListModel {
        id: activeModel
    }

    // Create storage directory
    Process {
        id: createStorage

        command: [
            "mkdir",
            "-p",
            notifWindow.dataDir
        ]

        running: true

        onExited: (exitCode) => {
            if (exitCode !== 0) {
                console.error(
                    "[Notification] Failed to create storage directory:",
                    exitCode
                )
                return
            }

            historyFile.path = notifWindow.historyPath

            console.log(
                "[Notification] Storage initialized:",
                notifWindow.historyPath
            )
        }
    }

    // Persistent notification history
    FileView {
        id: historyFile

        path: ""
        atomicWrites: true

        onLoaded: {
            try {
                const content = text().trim()

                const parsed = content
                    ? JSON.parse(content)
                    : []

                if (!Array.isArray(parsed))
                    throw new Error("Invalid notification history format")

                notifWindow.historyEntries = parsed

                console.log(
                    "[Notification] History loaded:",
                    parsed.length
                )

            } catch (error) {
                console.error(
                    "[Notification] Failed to parse history:",
                    error
                )

                notifWindow.historyEntries = []
            }

            notifWindow.historyLoaded = true

            notifWindow.flushHistoryWrites()
        }

        onLoadFailed: (error) => {
            console.log(
                "[Notification] History unavailable, starting fresh:",
                error
            )

            notifWindow.historyEntries = []
            notifWindow.historyLoaded = true

            notifWindow.flushHistoryWrites()
        }

        onSaved: {
            console.log("[Notification] History saved")
        }

        onSaveFailed: (error) => {
            console.error(
                "[Notification] Failed to save history:",
                error
            )
        }
    }

    // Notification server
    NotificationServer {
        id: notifServer

        actionIconsSupported: true
        actionsSupported: true
        bodySupported: true
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        persistenceSupported: false

        onNotification: (notif) => {
            const d = {
                uid: notifWindow.nextUid++,
                summary: notif.summary || "",
                body: notif.body || "",
                appName: notif.appName || "",
                urgency: notif.urgency !== undefined
                    ? Number(notif.urgency)
                    : 1,
                id: notif.id || 0,
                timestamp: new Date().toISOString()
            }

            console.log(
                "[Notification] Received:",
                d.summary
            )

            // Save every incoming notification
            notifWindow.saveNotification(d)

            if (activeModel.count < maxVisible) {
                activeModel.append(d)
            } else {
                notifWindow.enqueueNotification(d)
            }

            console.log(
                "[Notification] Active:",
                activeModel.count,
                "Queued:",
                pendingQueue.length
            )
        }
    }

    // ----------------------------------------
    // History management
    // ----------------------------------------

    function saveNotification(notification) {
        if (!historyLoaded) {
            pendingHistoryWrites = [
                ...pendingHistoryWrites,
                notification
            ]

            return
        }

        historyEntries = [
            ...historyEntries,
            notification
        ]

        persistHistory()
    }

    function flushHistoryWrites() {
        if (pendingHistoryWrites.length === 0)
            return

        historyEntries = [
            ...historyEntries,
            ...pendingHistoryWrites
        ]

        pendingHistoryWrites = []

        persistHistory()
    }

    function persistHistory() {
        if (!historyLoaded)
            return

        historyFile.setText(
            JSON.stringify(historyEntries, null, 2)
        )
    }

    // ----------------------------------------
    // Queue management
    // ----------------------------------------

    function enqueueNotification(notification) {
        pendingQueue = [
            ...pendingQueue,
            notification
        ]

        console.log(
            "[Notification] Enqueued:",
            notification.summary,
            "Queue:",
            pendingQueue.length
        )
    }

    function dequeueNotification() {
        if (pendingQueue.length === 0)
            return null

        const notification = pendingQueue[0]

        pendingQueue = pendingQueue.slice(1)

        return notification
    }

    // Fill available notification slots
    function fillSlots() {
        while (
            activeModel.count < maxVisible &&
            pendingQueue.length > 0
        ) {
            const notification = dequeueNotification()

            if (notification === null)
                break

            activeModel.append(notification)

            console.log(
                "[Notification] Queue promoted:",
                notification.summary
            )
        }

        console.log(
            "[Notification] Active:",
            activeModel.count,
            "Queued:",
            pendingQueue.length
        )
    }

    // Remove notification by unique ID
    function removeNotification(uid) {
        let index = -1

        for (let i = 0; i < activeModel.count; i++) {
            if (activeModel.get(i).uid === uid) {
                index = i
                break
            }
        }

        if (index === -1) {
            console.warn(
                "[Notification] Cannot find notification:",
                uid
            )
            return
        }

        console.log(
            "[Notification] Dismissed:",
            activeModel.get(index).summary
        )

        activeModel.remove(index)

        fillSlots()
    }

    // ----------------------------------------
    // Notification container
    // ----------------------------------------

    Item {
        anchors {
            top: parent.top
            topMargin: notifWindow.topMarginVal
            horizontalCenter: parent.horizontalCenter
        }

        width: notifWindow.cardWidth
        height: activeModel.count * notifWindow.cardHeight

        Repeater {
            model: activeModel

            delegate: NotifCard {
                property int notificationUid: model.uid

                width: notifWindow.cardWidth
                height: notifWindow.cardHeight

                y: index * notifWindow.cardHeight

                summary: model.summary
                body: model.body
                appName: model.appName
                urgency: model.urgency

                onDismissed: {
                    notifWindow.removeNotification(notificationUid)
                }
            }
        }
    }
}