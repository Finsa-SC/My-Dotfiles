import Quickshell
import Quickshell.Wayland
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

    property var pendingQueue: []
    property int nextUid: 0

    implicitHeight: activeModel.count > 0
        ? topMarginVal + activeModel.count * cardHeight + 20
        : 0

    ListModel {
        id: activeModel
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
                id: notif.id || 0
            }
            console.log("=== NOTIFICATION DATA ===")
                console.log("App:", notif.appName)
                console.log("Summary:", notif.summary)
                console.log("Body:", notif.body)
                console.log("Urgency:", notif.urgency)
                console.log("=========================")

            console.log(
                "[Notification] Received:",
                d.summary
            )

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

    // Queue management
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

    // Notification container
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