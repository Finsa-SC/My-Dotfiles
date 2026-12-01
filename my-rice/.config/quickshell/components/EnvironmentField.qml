
import QtQuick
import "../theme"

Item {
    id: root

    implicitHeight: 44

    property string label: ""
    property string value: ""
    property string varKey: ""
    property color accent: "#8aadf4"
    property bool nameEditing: false

    signal edited(string value)
    signal renameRequested(string newName)
    signal removeRequested()

    Column {
        anchors.fill: parent
        spacing: 2

        Row {
            width: parent.width
            height: 14
            spacing: 5

            Text {
                visible: !root.nameEditing
                text: root.label || "New variable"
                font.pixelSize: 9
                font.bold: true
                color: "#cad3f5"
                anchors.verticalCenter: parent.verticalCenter
            }

            TextInput {
                id: nameInput

                visible: root.nameEditing
                width: 145
                height: 14
                text: root.varKey
                font.pixelSize: 9
                font.bold: true
                color: root.accent
                selectByMouse: true
                clip: true

                onAccepted: {
                    root.renameRequested(text.trim())
                    root.nameEditing = false
                }

                onEditingFinished: {
                    if (root.nameEditing) {
                        root.renameRequested(text.trim())
                        root.nameEditing = false
                    }
                }

                Component.onCompleted: {
                    if (root.nameEditing)
                        forceActiveFocus()
                }
            }

            Item { width: 1; height: 1 }

            Text {
                text: "✎"
                font.pixelSize: 10
                color: "#8aadf4"
                anchors.verticalCenter: parent.verticalCenter

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.nameEditing = true
                        nameInput.forceActiveFocus()
                        nameInput.selectAll()
                    }
                }
            }

            Text {
                text: "×"
                font.pixelSize: 13
                color: "#ed8796"
                anchors.verticalCenter: parent.verticalCenter

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.removeRequested()
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 26
            radius: 6
            color: "#1e2030"
            border.color: inputField.activeFocus
                ? root.accent : "#363a4f"
            border.width: 1

            Behavior on border.color {
                ColorAnimation { duration: 150 }
            }

            TextInput {
                id: inputField

                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 8
                    rightMargin: 8
                }

                text: root.value
                font.pixelSize: 10
                color: "#cad3f5"
                echoMode: TextInput.Normal
                selectByMouse: true
                clip: true

                onEditingFinished: {
                    root.edited(text)
                }
            }
        }
    }

    onValueChanged: {
        if (!inputField.activeFocus)
            inputField.text = value
    }
}
