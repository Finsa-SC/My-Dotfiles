
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "."
import "../../theme"

PanelWindow {
    id: root

    visible: false
    color: "transparent"
    focusable: drawingMode

    function closeAnnotation() {
        visible = false
        objects = []
        redoStack = []
        currentObject = null
        canvas.requestPaint()
    }

    // =========================================
    // TOOLBAR POSITION
    // =========================================

    property int toolbarBottomMargin: 28

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusiveZone: -1

    // =========================================
    // ANNOTATION SETTINGS
    // =========================================

    property string tool: "pointer"
    property string shape: "rect"

    property string penColor: "#cba6f7"
    property real penSize: 4

    property bool shapeExpanded: false
    property bool colorExpanded: false
    property bool sizeExpanded: false

    property bool drawingMode: tool !== "pointer"

    property real textAnchorX: 0
    property real textAnchorY: 0

    property var objects: []
    property var redoStack: []
    property var currentObject: null

    property point startPoint: Qt.point(0, 0)

    // Pointer mode: toolbar only.
    // Drawing mode: canvas input.
    mask: Region {
        item: root.drawingMode ? canvasInput : toolbar
    }

    // =========================================
    // TOOL MANAGEMENT
    // =========================================

    function setTool(value) {
        tool = value

        shapeExpanded = false
        colorExpanded = false
        sizeExpanded = false
    }

    // =========================================
    // OBJECT MANAGEMENT
    // =========================================

    function commitObject(obj) {
        if (!obj)
            return

        var updated = objects.slice()
        updated.push(obj)

        objects = updated
        redoStack = []
        currentObject = null

        canvas.requestPaint()
    }

    function undo() {
        if (objects.length === 0)
            return

        var updatedObjects = objects.slice()
        var updatedRedo = redoStack.slice()

        updatedRedo.push(updatedObjects.pop())

        objects = updatedObjects
        redoStack = updatedRedo

        canvas.requestPaint()
    }

    function redo() {
        if (redoStack.length === 0)
            return

        var updatedObjects = objects.slice()
        var updatedRedo = redoStack.slice()

        updatedObjects.push(updatedRedo.pop())

        objects = updatedObjects
        redoStack = updatedRedo

        canvas.requestPaint()
    }

    function clearCanvas() {
        objects = []
        redoStack = []
        currentObject = null

        canvas.requestPaint()
    }

    // =========================================
    // CANVAS
    // =========================================

    Canvas {
        id: canvas

        anchors.fill: parent
        z: 0

        onPaint: {
            var ctx = getContext("2d")

            ctx.clearRect(0, 0, width, height)

            var list = root.objects.slice()

            if (root.currentObject)
                list.push(root.currentObject)

            for (var i = 0; i < list.length; i++) {
                var obj = list[i]

                ctx.lineWidth = obj.size
                ctx.lineCap = "round"
                ctx.lineJoin = "round"

                // Eraser uses destination-out.
                if (obj.kind === "eraser") {
                    ctx.globalCompositeOperation = "destination-out"
                    ctx.strokeStyle = "#000000"
                    ctx.fillStyle = "#000000"

                    if (obj.points.length === 1) {
                        ctx.beginPath()
                        ctx.arc(
                            obj.points[0].x,
                            obj.points[0].y,
                            obj.size / 2,
                            0,
                            Math.PI * 2
                        )
                        ctx.fill()
                    } else if (obj.points.length > 1) {
                        ctx.beginPath()
                        ctx.moveTo(
                            obj.points[0].x,
                            obj.points[0].y
                        )

                        for (var ep = 1; ep < obj.points.length; ep++) {
                            ctx.lineTo(
                                obj.points[ep].x,
                                obj.points[ep].y
                            )
                        }

                        ctx.stroke()
                    }

                    continue
                }

                // Normal drawing mode.
                ctx.globalCompositeOperation = "source-over"

                ctx.strokeStyle = obj.color
                ctx.fillStyle = obj.color

                // PEN
                if (obj.kind === "pen") {
                    if (obj.points.length === 1) {
                        ctx.beginPath()
                        ctx.arc(
                            obj.points[0].x,
                            obj.points[0].y,
                            obj.size / 2,
                            0,
                            Math.PI * 2
                        )
                        ctx.fill()
                        continue
                    }

                    if (obj.points.length < 2)
                        continue

                    ctx.beginPath()
                    ctx.moveTo(
                        obj.points[0].x,
                        obj.points[0].y
                    )

                    for (var j = 1; j < obj.points.length; j++) {
                        ctx.lineTo(
                            obj.points[j].x,
                            obj.points[j].y
                        )
                    }

                    ctx.stroke()
                }

                // RECTANGLE
                else if (obj.kind === "rect") {
                    ctx.strokeRect(
                        obj.x1,
                        obj.y1,
                        obj.x2 - obj.x1,
                        obj.y2 - obj.y1
                    )
                }

                // OVAL
                else if (obj.kind === "oval") {
                    var left = Math.min(obj.x1, obj.x2)
                    var top = Math.min(obj.y1, obj.y2)

                    var ovalWidth = Math.abs(obj.x2 - obj.x1)
                    var ovalHeight = Math.abs(obj.y2 - obj.y1)

                    ctx.beginPath()
                    ctx.ellipse(
                        left,
                        top,
                        ovalWidth,
                        ovalHeight
                    )
                    ctx.stroke()
                }


                // LINE
                else if (obj.kind === "line") {
                    ctx.beginPath()
                    ctx.moveTo(obj.x1, obj.y1)
                    ctx.lineTo(obj.x2, obj.y2)
                    ctx.stroke()
                }

                // ARROW
                else if (obj.kind === "arrow") {
                    var angle = Math.atan2(
                        obj.y2 - obj.y1,
                        obj.x2 - obj.x1
                    )

                    var head = Math.max(obj.size * 3, 12)

                    ctx.beginPath()

                    ctx.moveTo(obj.x1, obj.y1)
                    ctx.lineTo(obj.x2, obj.y2)

                    ctx.moveTo(
                        obj.x2 - head * Math.cos(angle - Math.PI / 6),
                        obj.y2 - head * Math.sin(angle - Math.PI / 6)
                    )

                    ctx.lineTo(obj.x2, obj.y2)

                    ctx.lineTo(
                        obj.x2 - head * Math.cos(angle + Math.PI / 6),
                        obj.y2 - head * Math.sin(angle + Math.PI / 6)
                    )

                    ctx.stroke()
                }

                // TEXT
                else if (obj.kind === "text") {
                    ctx.font = obj.size * 4 + "px sans-serif"
                    ctx.textBaseline = "alphabetic"

                    ctx.fillStyle = obj.color
                    ctx.fillText(
                        obj.text,
                        obj.x1,
                        obj.y1
                    )
                }
            }

            // Always restore normal composition.
            ctx.globalCompositeOperation = "source-over"
        }
    }

    // =========================================
    // CANVAS INPUT
    // =========================================

    MouseArea {
        id: canvasInput

        anchors.fill: parent
        z: 1

        enabled: root.drawingMode

        acceptedButtons: Qt.LeftButton
        hoverEnabled: true

        cursorShape: root.tool === "text"
            ? Qt.IBeamCursor
            : Qt.CrossCursor

        onPressed: mouse => {
            var pos = Qt.point(mouse.x, mouse.y)

            // ---------------------------------
            // ERASER
            // ---------------------------------

            if (root.tool === "eraser") {
                root.currentObject = {
                    kind: "eraser",
                    size: root.penSize,
                    points: [pos]
                }

                canvas.requestPaint()
                return
            }

            // ---------------------------------
            // TEXT
            // ---------------------------------

            if (root.tool === "text") {
                root.textAnchorX = pos.x
                root.textAnchorY = pos.y

                editor.text = ""
                editor.font.pixelSize = root.penSize * 4
                editor.color = root.penColor

                editor.x = pos.x
                editor.y = pos.y - 12

                editor.visible = true
                editor.forceActiveFocus()

                return
            }

            root.startPoint = pos

            // ---------------------------------
            // PEN
            // ---------------------------------

            if (root.tool === "pen") {
                root.currentObject = {
                    kind: "pen",
                    color: root.penColor,
                    size: root.penSize,
                    points: [pos]
                }
            }

            // ---------------------------------
            // SHAPE
            // ---------------------------------

            else if (root.tool === "shape") {
                root.currentObject = {
                    kind: root.shape,
                    color: root.penColor,
                    size: root.penSize,

                    x1: pos.x,
                    y1: pos.y,

                    x2: pos.x,
                    y2: pos.y
                }
            }

            canvas.requestPaint()
        }

        onPositionChanged: mouse => {
            if (!pressed)
                return

            var pos = Qt.point(mouse.x, mouse.y)

            // ---------------------------------
            // ERASER
            // ---------------------------------

            if (root.tool === "eraser" && root.currentObject) {
                var updatedEraser = Object.assign(
                    {},
                    root.currentObject
                )

                var eraserPoints = root.currentObject.points.slice()

                eraserPoints.push(pos)

                updatedEraser.points = eraserPoints
                root.currentObject = updatedEraser

                canvas.requestPaint()
                return
            }

            // ---------------------------------
            // PEN
            // ---------------------------------

            if (root.tool === "pen" && root.currentObject) {
                var updated = Object.assign(
                    {},
                    root.currentObject
                )

                var updatedPoints = root.currentObject.points.slice()

                updatedPoints.push(pos)

                updated.points = updatedPoints
                root.currentObject = updated
            }

            // ---------------------------------
            // SHAPE
            // ---------------------------------

            if (root.tool === "shape" && root.currentObject) {
                var updatedShape = Object.assign(
                    {},
                    root.currentObject
                )

                updatedShape.x2 = pos.x
                updatedShape.y2 = pos.y

                root.currentObject = updatedShape
            }

            canvas.requestPaint()
        }

        onReleased: {
            if (root.currentObject)
                root.commitObject(root.currentObject)
        }

        onCanceled: {
            if (root.currentObject)
                root.commitObject(root.currentObject)
        }
    }

    // =========================================
    // TEXT EDITOR
    // =========================================

    TextInput {
        id: editor

        visible: false
        z: 5

        width: Math.max(1, implicitWidth)
        height: Math.max(font.pixelSize * 1.5, 1)

        color: root.penColor
        font.pixelSize: root.penSize * 4
        font.family: "sans-serif"

        selectionColor: Colors.mochaMauve
        selectedTextColor: Colors.mochaBase

        selectByMouse: true
        focus: visible

        // Align glyph baseline with the clicked position.
        baselineOffset: fontMetrics.ascent

        FontMetrics {
            id: fontMetrics
            font: editor.font
        }

        onAccepted: {
            if (text.trim().length > 0) {
                root.commitObject({
                    kind: "text",
                    text: text,

                    x1: root.textAnchorX,
                    y1: root.textAnchorY - 12 + fontMetrics.ascent,

                    color: root.penColor,
                    size: root.penSize
                })
            }

            visible = false
            root.forceActiveFocus()
        }

        Keys.onEscapePressed: {
            visible = false
            text = ""
            root.forceActiveFocus()
        }
    }

    // =========================================
    // TOOLBAR
    // =========================================

    AnnotationToolbar {
        id: toolbar

        z: 10

        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: 28
        }

        selectedTool: root.tool
        selectedShape: root.shape
        selectedColor: root.penColor
        selectedSize: root.penSize

        onToolSelected: value => {
            root.setTool(value)
        }

        onShapeSelected: value => {
            root.shape = value
            root.setTool("shape")
        }

        onColorSelected: value => {
            root.penColor = value
        }

        onSizeSelected: value => {
            root.penSize = value
        }

        onUndoRequested: root.undo()
        onRedoRequested: root.redo()
        onClearRequested: root.clearCanvas()
    }
}
