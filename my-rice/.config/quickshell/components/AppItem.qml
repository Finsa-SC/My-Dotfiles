
import Quickshell
import QtQuick
import QtQuick.Controls
import "../theme"

Item {
    id: appItem

    property string appName: ""
    property string appIcon: ""
    property string appExec: ""

    property string iconSource: ""
    property string iconFallbackSource: ""

    property string appType: "desktop"

    property real itemWidth: 60
    property bool selected: false
    property bool pinned: false

    signal activated()
    signal pinToggled()
    signal deleteRequested()

    width: itemWidth
    height: itemWidth + 24

    Rectangle {
        anchors.fill: parent
        radius: 10

        color: selected
            ? Colors.surface
            : hoverArea.containsMouse
                ? Colors.border
                : "transparent"

        border.color: selected
            ? Colors.mauve
            : "transparent"

        border.width: selected ? 1 : 0

        Behavior on color {
            ColorAnimation { duration: 150 }
        }
    }

    Column {
        anchors.centerIn: parent

        width: parent.width
        spacing: 4

        Item {
            width: 44
            height: 44

            anchors.horizontalCenter: parent.horizontalCenter

            Image {
                id: iconImg
                anchors.fill: parent

                source: iconSource !== ""
                    ? iconSource
                    : "file:///usr/share/icons/Papirus/48x48/apps/" +
                        appIcon + ".svg"

                sourceSize.width: 256
                sourceSize.height: 256

                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                mipmap: true

                onStatusChanged: {
                    if (status !== Image.Error)
                        return

                    if (iconFallbackSource !== "" &&
                        source.toString() !== iconFallbackSource) {
                        source = iconFallbackSource
                    } else if (appIcon !== "" &&
                               source.toString().endsWith(".svg")) {
                        source =
                            "file:///usr/share/icons/Papirus/48x48/apps/" +
                            appIcon + ".png"
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: 10
                color: Colors.surface

                visible: iconImg.status === Image.Error

                Text {
                    anchors.centerIn: parent
                    text: appName.charAt(0).toUpperCase()
                    font.pixelSize: 18
                    font.bold: true
                    color: Colors.mauve
                }
            }
        }

        Text {
            width: parent.width - 4

            text: appName
            font.pixelSize: 9
            color: Colors.textPrimary

            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
    }

    MouseArea {
        id: hoverArea

        anchors.fill: parent
        hoverEnabled: true

        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                appContextMenu.popup()
            } else {
                appItem.activated()
            }
        }
    }

    Menu {
        id: appContextMenu

        background: Rectangle {
            implicitWidth: 145
            implicitHeight: appItem.appType === "web" ? 76 : 42

            color: Colors.surface
            radius: 8

            border.width: 1
            border.color: Colors.border
        }

        MenuItem {
            text: appItem.pinned ? "Unpin" : "Pin"

            contentItem: Text {
                text: parent.text
                color: Colors.textPrimary
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }

            background: Rectangle {
                radius: 6

                color: parent.hovered
                    ? Colors.border
                    : "transparent"
            }

            onTriggered: appItem.pinToggled()
        }

        MenuItem {
            visible: appItem.appType === "web"
            text: "Delete"

            contentItem: Text {
                text: parent.text
                color: Colors.red
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }

            background: Rectangle {
                radius: 6

                color: parent.hovered
                    ? Colors.border
                    : "transparent"
            }

            onTriggered: appItem.deleteRequested()
        }
    }
}
