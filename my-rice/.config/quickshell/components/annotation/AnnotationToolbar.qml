
import QtQuick
import "../../theme"

Item {
    id: root

    readonly property int buttonSize: 36
    readonly property int buttonRadius: 8
    readonly property int buttonSpacing: 4

    property string selectedTool: "pointer"
    property string selectedShape: "rect"
    property string selectedColor: Colors.mochaMauve
    property real selectedSize: 4

    signal toolSelected(string value)
    signal shapeSelected(string value)
    signal colorSelected(string value)
    signal sizeSelected(real value)

    signal undoRequested()
    signal redoRequested()
    signal clearRequested()

    property bool shapeExpanded: false
    property bool colorExpanded: false
    property bool sizeExpanded: false

    readonly property var shapes: [
        "rect", "oval", "line", "arrow"
    ]

    readonly property var shapeNames: [
        "Rectangle", "Oval", "Line", "Arrow"
    ]

    readonly property var palette: [
        "#f5e0dc",
        "#f38ba8",
        "#fab387",
        "#f9e2af",
        "#a6e3a1",
        "#94e2d5",
        "#89dceb",
        "#89b4fa",
        "#cba6f7",
        "#f5c2e7",
        "#cdd6f4",
        "#bac2de"
    ]

    width: mainColumn.implicitWidth + 20
    height: mainColumn.implicitHeight + 20

    function cycleShape(direction) {
        var index = shapes.indexOf(selectedShape)
        index = (index + direction + shapes.length) % shapes.length
        shapeSelected(shapes[index])
    }

    Rectangle {
        anchors.fill: parent
        radius: 14

        color: Colors.mochaBase
        border.color: Colors.mochaSurface2
        border.width: 1

        opacity: 0.97
    }

    Column {
        id: mainColumn

        anchors.centerIn: parent
        spacing: root.buttonSpacing

        // Shape picker
        Grid {
            visible: root.shapeExpanded

            columns: 4
            spacing: 5

            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: [
                    { id: "rect", icon: "□" },
                    { id: "oval", icon: "○" },
                    { id: "line", icon: "／" },
                    { id: "arrow", icon: "⇩" }
                ]

                Rectangle {
                    required property var modelData

                    width: 32
                    height: 32
                    radius: 7

                    color: root.selectedShape === modelData.id
                        ? Colors.mochaSurface2
                        : Colors.mochaSurface0

                    border.width: root.selectedShape === modelData.id ? 1 : 0
                    border.color: Colors.mochaMauve

                    Text {
                        anchors.centerIn: parent

                        text: parent.modelData.icon
                        color: root.selectedShape === parent.modelData.id
                            ? Colors.mochaMauve
                            : Colors.mochaText

                        font.pixelSize: 19
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            root.shapeSelected(parent.modelData.id)
                        }
                    }
                }
            }
        }

        // Color picker
        Grid {
            visible: root.colorExpanded

            columns: 6
            spacing: 5

            Repeater {
                model: root.palette

                Rectangle {
                    required property string modelData

                    width: 19
                    height: 19
                    radius: 10

                    color: modelData
                    border.width: root.selectedColor === modelData ? 2 : 0
                    border.color: Colors.mochaText

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root.colorSelected(parent.modelData)
                            root.colorExpanded = false
                        }
                    }
                }
            }
        }

        // Size picker
        Row {
            visible: root.sizeExpanded

            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            Rectangle {
                width: 25
                height: 25
                radius: 6
                color: Colors.mochaSurface1

                Text {
                    anchors.centerIn: parent
                    text: "−"
                    color: Colors.mochaText
                    font.pixelSize: 16
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.sizeSelected(
                        Math.max(1, root.selectedSize - 1)
                    )
                }
            }

            Text {
                text: root.selectedSize + " px"
                color: Colors.mochaText
                font.pixelSize: 11
                anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
                width: 25
                height: 25
                radius: 6
                color: Colors.mochaSurface1

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: Colors.mochaText
                    font.pixelSize: 16
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.sizeSelected(
                        Math.min(30, root.selectedSize + 1)
                    )
                }
            }
        }

        // Main toolbar
        Row {
            spacing: 4

            Repeater {
                model: [
                    { id: "pointer", icon: "↖" },
                    { id: "pen", icon: "✎" },
                    { id: "text", icon: "T" },
                    { id: "eraser", icon: "⌫" }
                ]

                Rectangle {
                    required property var modelData

                    width: 34
                    height: 34
                    radius: 8

                    color: root.selectedTool === modelData.id
                        ? Colors.mochaSurface2
                        : "transparent"

                    Text {
                        anchors.centerIn: parent

                        text: parent.modelData.icon
                        color: root.selectedTool === parent.modelData.id
                            ? Colors.mochaMauve
                            : Colors.mochaText

                        font.pixelSize: 17
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            root.toolSelected(parent.modelData.id)
                            root.shapeExpanded = false
                        }
                    }
                }
            }

            // Single shape button
            Rectangle {
                width: 34
                height: 34
                radius: 8

                color: root.selectedTool === "shape"
                    ? Colors.mochaSurface2
                    : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "◇"

                    color: root.selectedTool === "shape"
                        ? Colors.mochaMauve
                        : Colors.mochaText

                    font.pixelSize: 19
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        root.shapeExpanded = !root.shapeExpanded
                        root.colorExpanded = false
                        root.sizeExpanded = false
                        root.toolSelected("shape")
                    }
                }
            }

            // Color
            Rectangle {
                width: 34
                height: 34
                radius: 8
                color: "transparent"

                Rectangle {
                    width: 19
                    height: 19
                    radius: 10
                    color: root.selectedColor
                    anchors.centerIn: parent

                    border.color: Colors.mochaSurface2
                    border.width: 2
                }

                MouseArea {
                    anchors.fill: parent

                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        root.colorExpanded = !root.colorExpanded
                        root.shapeExpanded = false
                        root.sizeExpanded = false
                    }
                }
            }

            // Size
            Rectangle {
                width: 34
                height: 34
                radius: 8

                color: root.sizeExpanded
                    ? Colors.mochaSurface2
                    : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "PX"
                    color: Colors.mochaText
                    font.pixelSize: 17
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        root.sizeExpanded = !root.sizeExpanded
                        root.shapeExpanded = false
                        root.colorExpanded = false
                    }
                }
            }

            Rectangle {
                width: 1
                height: 23
                color: Colors.mochaSurface2
                anchors.verticalCenter: parent.verticalCenter
            }

            // Undo
            Rectangle {
                width: 30
                height: 34
                radius: 8
                color: "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "↶"
                    color: Colors.mochaText
                    font.pixelSize: 19
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.undoRequested()
                    cursorShape: Qt.PointingHandCursor
                }
            }

            // Redo
            Rectangle {
                width: 30
                height: 34
                radius: 8
                color: "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "↷"
                    color: Colors.mochaText
                    font.pixelSize: 19
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.redoRequested()
                    cursorShape: Qt.PointingHandCursor
                }
            }

            // Clear
            Rectangle {
                width: 30
                height: 34
                radius: 8
                color: "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    color: Colors.mochaRed
                    font.pixelSize: 21
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.clearRequested()
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }
}
