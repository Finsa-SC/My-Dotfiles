import Quickshell
import QtQuick
import "../theme"

PopupWindow {
    id: root

    property var anchorWindow
    property real anchorX: 54
    property real anchorY: 0
    property var featureStates: ({})

    signal featureToggled(string key, bool enabled)

    anchor.window: root.anchorWindow
    anchor.rect.x: root.anchorX
    anchor.rect.y: root.anchorY

    implicitWidth: 230
    implicitHeight: 320
    color: "transparent"

    property var features: [
        { key: "cockpit", label: "Cockpit" },
        { key: "notifications", label: "Notifications" },
        { key: "drawer", label: "App Drawer" },
        { key: "process", label: "Process Panel" },
        { key: "environment", label: "Environment" },
        { key: "expand", label: "Expand Panel" },
        { key: "splash", label: "Splash Screen" }
    ]

    Rectangle {
        anchors.fill: parent
        radius: 14
        color: Colors.panelBg
        border.color: Colors.panelBorder
        border.width: 1

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            Row {
                width: parent.width
                height: 24
                spacing: 8

                Text {
                    text: "Feature Control"
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: 15
                    font.bold: true
                    color: Colors.textPrimary
                }

            }

            Rectangle {
                width: parent.width
                height: 1
                color: Colors.panelBorder
            }

            Repeater {
                model: root.features

                delegate: Row {
                    id: featureRow
                    width: parent.width
                    height: 25
                    spacing: 8

                    property string featureKey: modelData.key
                    property string featureLabel: modelData.label
                    property bool enabledFeature: root.featureStates
                        && root.featureStates[featureKey] === true

                    Text {
                        width: 155
                        anchors.verticalCenter: parent.verticalCenter
                        text: featureRow.featureLabel
                        font.pixelSize: 12
                        color: Colors.textPrimary
                    }

                    Rectangle {
                        id: toggleTrack
                        width: 34
                        height: 19
                        radius: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: featureRow.enabledFeature ? Colors.wsActive : Colors.wsBg
                        border.color: Colors.panelBorder
                        border.width: 1

                        Behavior on color {
                            ColorAnimation { duration: 150 }
                        }

                        Rectangle {
                            width: 13
                            height: 13
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            x: featureRow.enabledFeature ? parent.width - width - 3 : 3
                            color: Colors.textPrimary

                            Behavior on x {
                                NumberAnimation { duration: 150 }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.featureToggled(
                                featureRow.featureKey,
                                !featureRow.enabledFeature
                            )
                        }
                    }
                }
            }
        }
    }
}
