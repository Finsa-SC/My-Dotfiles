import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtCore
import QtQuick.Effects
import "../theme"

PanelWindow {
    id: expandPanel

    anchors { top: true; right: true; bottom: true }
    exclusiveZone: 0

    implicitWidth: isExpanded ? Quickshell.screens[0].width * 0.3 : 0
    color: "transparent"

    property bool isExpanded: false
    property string title: ""
    property string artist: ""
    property string artUrl: ""
    property bool playing: false
    property var cavaBars: [0,0,0,0,0,0,0,0,0,0,0,0]

    property var eqGains: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
    property var eqFreqs: [
        "32Hz",
        "64Hz",
        "125Hz",
        "250Hz",
        "500Hz",
        "1kHz",
        "2kHz",
        "4kHz",
        "8kHz",
        "16kHz"
    ]

    function setEqGain(index, gain) {
        let updated = eqGains.slice()

        updated[index] = Math.max(-12, Math.min(12, gain))

        eqGains = updated
    }

    onIsExpandedChanged: {
        if (isExpanded && !metadataProc.running)
            metadataProc.running = true
    }

    function executePlayerctl(action) {
        playerctlProc.command = ["playerctl", action]
        playerctlProc.running = true
        metadataRefreshTimer.restart()
    }

    function toggle() {
        isExpanded = !isExpanded
    }

    Behavior on implicitWidth {
        NumberAnimation { duration: 300; easing.type: Easing.OutQuart }
    }

    // ── Processes ──────────────────────────────────────────────────────

    Process {
        id: metadataProc
        command: ["playerctl", "metadata", "--format", "TITLE={{title}}||ARTIST={{artist}}||STATUS={{status}}||ART={{mpris:artUrl}}||URL={{xesam:url}}"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim()
                var getValue = function(key) {
                    var match = raw.match(new RegExp(key + "=([^|]*)(?:\\|\\||$)"))
                    return match ? match[1].trim() : ""
                }
                expandPanel.title   = getValue("TITLE")
                expandPanel.artist  = getValue("ARTIST")
                expandPanel.playing = (getValue("STATUS") === "Playing")
                var url = getValue("ART")
                var youtubeUrl = getValue("URL")
                if (url === "") {
                    if (youtubeUrl !== "") {
                        lastfmProc.query = youtubeUrl
                        lastfmProc.running = true
                    }
                } else {
                    expandPanel.artUrl = url
                }
            }
        }
    }

    Process {
        id: lastfmProc
        property string query: ""
        command: ["bash", "-c", "echo '" + query + "' | grep -oP '(?<=v=)[^&]+' | head -1 | xargs -I{} echo 'https://img.youtube.com/vi/{}/maxresdefault.jpg'"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var url = text.trim()
                if (url !== "") expandPanel.artUrl = url
            }
        }
    }

    Timer {
        interval: 2000
        running: expandPanel.isExpanded
        repeat: true
        onTriggered: {
            if (!metadataProc.running)
                metadataProc.running = true
        }
    }

    Timer {
        id: metadataRefreshTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (!metadataProc.running)
                metadataProc.running = true
        }
    }

    Process {
        id: playerctlProc
        running: false
    }

    Process {
        id: cavaProc
        command: ["cava", "-p", Quickshell.env("HOME") + "/.config/cava/quickshell-config"]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                var trimmed = line.trim()
                if (trimmed === "") return
                var nums = trimmed.split(" ").filter(x => x !== "" && !isNaN(parseInt(x)))
                if (nums.length >= 12)
                    expandPanel.cavaBars = nums.slice(0, 12).map(x => parseInt(x) / 100.0)
            }
        }
        Component.onCompleted: running = true
    }

    // ── UI ─────────────────────────────────────────────────────────────

    Rectangle {
        anchors.fill: parent
        color: "#1e2030"
        border.color: "#363a4f"
        border.width: 1
        visible: expandPanel.isExpanded
        clip: true

        // Background grid
        Canvas {
            anchors.fill: parent
            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.strokeStyle = "rgba(80,160,255,0.05)"
                ctx.lineWidth = 1
                for (var x = 0; x < width; x += 24) {
                    ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke()
                }
                for (var y = 0; y < height; y += 24) {
                    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke()
                }
            }
        }

        Column {
            id: mainColumn
            anchors { fill: parent; margins: 16 }
            spacing: 10

            // ── SECTION 1: Disk + CAVA ──────────────────────────────────
            Item {
                width: parent.width
                height: 140

                Row {
                    anchors { right: diskContainer.left; rightMargin: 40; verticalCenter: parent.verticalCenter }
                    spacing: 5
                    Repeater {
                        model: 5
                        delegate: Item {
                            id: leftBarItem
                            width: 8; height: 130
                            property real barValue: expandPanel.cavaBars[index]
                            Column {
                                anchors.bottom: parent.bottom
                                width: parent.width; spacing: 2
                                Repeater {
                                    model: 13
                                    delegate: Rectangle {
                                        required property int index
                                        width: 8; height: 7; radius: 2
                                        property real threshold: (12 - index) / 13.0
                                        color: leftBarItem.barValue >= threshold
                                            ? Qt.rgba(0.3 + leftBarItem.barValue * 0.4, 0.4 + leftBarItem.barValue * 0.2, 1.0, 0.85)
                                            : Qt.rgba(1, 1, 1, 0.05)
                                        Behavior on color { ColorAnimation { duration: 60 } }
                                    }
                                }
                            }
                        }
                    }
                }
                Item {
                    id: diskContainer
                    anchors.centerIn: parent
                    width: 140; height: 140

                    property real drumValue: expandPanel.cavaBars[1] || 0
                    property int currentParticle: 0

                    // TIMER GENERATOR
                    Timer {
                        id: auraGenerator
                        interval: 800
                        running: expandPanel.playing
                        repeat: true
                        onTriggered: {
                            var p = particleRepeater.itemAt(diskContainer.currentParticle)
                            if (p && !p.isAnimating) {
                                p.startX = (Math.random() * 190) - 100
                                p.startY = (Math.random() * 160) - 50
                                p.driftY = -(Math.random() * 30) - 20
                                p.fire()
                                diskContainer.currentParticle = (diskContainer.currentParticle + 1) % 8
                            }
                        }
                    }
                    // Ring 1 biru
                    Rectangle {
                        anchors.centerIn: parent
                        width: 130 + (expandPanel.playing ? (15 + (diskContainer.drumValue * 60)) : 10)
                        height: width; radius: width / 2
                        color: "transparent"; border.color: "#8aadf4"; border.width: 2; opacity: 0.3
                        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                    }
                    // Ring 2 ungu
                    Rectangle {
                        anchors.centerIn: parent
                        width: 130 + (expandPanel.playing ? (25 + (diskContainer.drumValue * 80)) : 20)
                        height: width; radius: width / 2
                        color: "transparent"; border.color: "#c6a0f6"; border.width: 1; opacity: 0.15
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
                    }

                    // 2. PIRINGAN HITAM UTAMA (Di tengah)
                    Rectangle {
                        id: diskBody
                        anchors.centerIn: parent
                        width: 130; height: 130; radius: 65
                        color: "#111"; border.color: "#ff6bb5"; border.width: 2

                        scale: expandPanel.playing ? (1.0 + (diskContainer.drumValue * 0.06)) : 1.0
                        Behavior on scale { NumberAnimation { duration: 80; easing.type: Easing.OutQuad } }

                        RotationAnimator {
                            target: diskBody; from: 0; to: 360
                            duration: 20000; loops: Animation.Infinite
                            running: expandPanel.playing
                        }
                        Image {
                            id: diskImage
                            anchors.fill: parent
                            source: expandPanel.artUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                        }
                        MultiEffect {
                            source: diskImage; anchors.fill: diskImage
                            maskEnabled: true
                            maskSource: ShaderEffectSource {
                                sourceItem: Rectangle { width: diskBody.width; height: diskBody.height; radius: 65 }
                            }
                        }
                    }

                    // 3. REPEATER PARTIKEL AURA
                    Repeater {
                        id: particleRepeater
                        model: 8
                        delegate: Text {
                            id: musicIcon
                            anchors.centerIn: parent

                            text: index % 3 === 0 ? "♫" : (index % 3 === 1 ? "♬" : "♪")
                            font.pixelSize: 16
                            font.bold: true
                            color: "#8aadf4"
                            opacity: 0.0
                            scale: 0.0

                            property real startX: 0
                            property real startY: 0
                            property real driftY: -40
                            property bool isAnimating: false

                            function fire() {
                                ambienAnimation.restart()
                            }

                            transform: Translate {
                                id: trans
                                x: musicIcon.startX
                                y: musicIcon.startY
                            }

                            SequentialAnimation {
                                id: ambienAnimation
                                onStarted: musicIcon.isAnimating = true
                                onFinished: {
                                    musicIcon.isAnimating = false
                                    musicIcon.opacity = 0.0
                                    musicIcon.scale = 0.0
                                }

                                ParallelAnimation {
                                    NumberAnimation {
                                        target: trans; property: "y";
                                        from: musicIcon.startY; to: musicIcon.startY + musicIcon.driftY;
                                        duration: 2000; easing.type: Easing.OutCubic
                                    }

                                    SequentialAnimation {
                                        ParallelAnimation {
                                            NumberAnimation { target: musicIcon; property: "scale"; from: 0.0; to: 1.5; duration: 600; easing.type: Easing.OutBack }
                                            NumberAnimation { target: musicIcon; property: "opacity"; from: 0.0; to: 0.8; duration: 500 }
                                        }

                                        PauseAnimation { duration: 600 }

                                        ParallelAnimation {
                                            NumberAnimation { target: musicIcon; property: "scale"; to: 0.0; duration: 800; easing.type: Easing.InQuad }
                                            NumberAnimation { target: musicIcon; property: "opacity"; to: 0.0; duration: 800 }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    anchors { left: diskContainer.right; leftMargin: 40; verticalCenter: parent.verticalCenter }
                    spacing: 5
                    Repeater {
                        model: 5
                        delegate: Item {
                            id: rightBarItem
                            width: 8; height: 130
                            property real barValue: expandPanel.cavaBars[4 - index]
                            Column {
                                anchors.bottom: parent.bottom
                                width: parent.width; spacing: 2
                                Repeater {
                                    model: 13
                                    delegate: Rectangle {
                                        required property int index
                                        width: 8; height: 7; radius: 2
                                        property real threshold: (12 - index) / 13.0
                                        color: rightBarItem.barValue >= threshold
                                            ? Qt.rgba(0.3 + rightBarItem.barValue * 0.4, 0.4 + rightBarItem.barValue * 0.2, 1.0, 0.85)
                                            : Qt.rgba(1, 1, 1, 0.05)
                                        Behavior on color { ColorAnimation { duration: 60 } }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── SECTION 2: Title ────────────────────────────────────────
            Text {
                width: parent.width
                text: expandPanel.title
                color: "#cad3f5"
                font.pixelSize: 15
                font.weight: Font.SemiBold
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
            }

            // ── SECTION 3: Artist ───────────────────────────────────────
            Text {
                width: parent.width
                text: expandPanel.artist
                color: "#a5adcb"
                font.pixelSize: 12
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
            }

            // ── SECTION 4: Media Controls ───────────────────────────────
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 20

                Repeater {
                    model: [
                        { icon: "⏮", action: "previous" },
                        { icon: expandPanel.playing ? "⏸" : "▶", action: "play-pause" },
                        { icon: "⏭", action: "next" }
                    ]

                    delegate: Rectangle {
                        required property var modelData

                        width: 40
                        height: 40
                        radius: 20

                        color: ctrlMa.containsMouse ? "#1a2a4a" : "#1e2030"
                        border.color: "#363a4f"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.pixelSize: 16
                            color: "#c6a0f6"
                        }

                        MouseArea {
                            id: ctrlMa
                            anchors.fill: parent
                            hoverEnabled: true

                            onClicked: {
                                expandPanel.executePlayerctl(modelData.action)
                            }
                        }
                    }
                }
            }

            // ── SECTION 5: GIF (center) + Jukebox (right behind) ────────
            Item {
                width: parent.width
                height: mainColumn.height - 140 - 15 - 14 - 40 - (10 * 4) - 10 - 180
                clip: true

                // GIF utama di tengah
                AnimatedImage {
                    id: gifImage
                    property real targetSize: Quickshell.screens[0].width * 0.12

                    width: targetSize
                    height: targetSize
                    z: 2

                    anchors.centerIn: parent

                    source: expandPanel.playing
                        ? Quickshell.env("HOME") + "/.config/assets/oguri-cap.gif"
                        : Quickshell.env("HOME") + "/.config/assets/sleepy-oguri.gif"
                    fillMode: Image.PreserveAspectCrop
                    layer.enabled: false
                }

                // ── JUKEBOX (di kanan belakang GIF) ─────────────────────
                Item {
                    id: jukeboxFallback
                    property real jukeSize: Quickshell.screens[0].width * 0.12

                    width: jukeSize
                    height: jukeSize
                    z: 1

                    anchors {
                        verticalCenter: gifImage.verticalCenter
                        left: gifImage.horizontalCenter
                        leftMargin: -20
                    }

                    Image {
                        anchors.fill: parent
                        source: Quickshell.env("HOME") + "/.config/assets/Jukebox.png"
                        fillMode: Image.PreserveAspectFit
                        opacity: 1.0
                    }

                    Repeater {
                        id: jukeParticleRepeater
                        model: 6
                        delegate: Text {
                            id: jukeIcon
                            anchors.centerIn: parent
                            text: index % 3 === 0 ? "♫" : (index % 3 === 1 ? "♬" : "♪")
                            font.pixelSize: 11
                            color: "#c6a0f6"
                            opacity: 0.0
                            scale: 0.0

                            property real startX: 0
                            property real startY: 0
                            property real driftY: -30
                            property bool isAnimating: false

                            function fire() { jukeAnim.restart() }

                            transform: Translate {
                                id: jukeTrans
                                x: jukeIcon.startX
                                y: jukeIcon.startY
                            }

                            SequentialAnimation {
                                id: jukeAnim
                                onStarted: jukeIcon.isAnimating = true
                                onFinished: {
                                    jukeIcon.isAnimating = false
                                    jukeIcon.opacity = 0.0
                                    jukeIcon.scale = 0.0
                                }
                                ParallelAnimation {
                                    NumberAnimation {
                                        target: jukeTrans; property: "y"
                                        from: jukeIcon.startY; to: jukeIcon.startY + jukeIcon.driftY
                                        duration: 1800; easing.type: Easing.OutCubic
                                    }
                                    SequentialAnimation {
                                        ParallelAnimation {
                                            NumberAnimation { target: jukeIcon; property: "scale"; from: 0.0; to: 1.2; duration: 500; easing.type: Easing.OutBack }
                                            NumberAnimation { target: jukeIcon; property: "opacity"; from: 0.0; to: 0.7; duration: 400 }
                                        }
                                        PauseAnimation { duration: 500 }
                                        ParallelAnimation {
                                            NumberAnimation { target: jukeIcon; property: "scale"; to: 0.0; duration: 800; easing.type: Easing.InQuad }
                                            NumberAnimation { target: jukeIcon; property: "opacity"; to: 0.0; duration: 800 }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    QtObject {
                        id: jukeParticle
                        property int current: 0
                    }

                    Timer {
                        interval: 900
                        running: jukeboxFallback.visible && expandPanel.playing
                        repeat: true
                        onTriggered: {
                            var p = jukeParticleRepeater.itemAt(jukeParticle.current)
                            if (p && !p.isAnimating) {
                                var halfSpreadX = jukeboxFallback.width * 0.9
                                p.startX = (Math.random() * (jukeboxFallback.width * 2)) - halfSpreadX
                                p.startY = (Math.random() * 40) - 70
                                p.driftY = -(Math.random() * 25) - 15
                                p.fire()
                                jukeParticle.current = (jukeParticle.current + 1) % 6
                            }
                        }
                    }
                }
            }

            // ── SECTION 6: Equalizer ────────────────────────────────────────
            Item {
                width: parent.width
                height: 160

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 1
                    color: "#363a4f"
                }

                Row {
                    anchors.centerIn: parent
                    spacing: (parent.width - 10 * 24) / 9

                    Repeater {
                        model: 10

                        delegate: Item {
                            id: eqBandItem

                            required property int index

                            width: 24
                            height: 160

                            property real gain: expandPanel.eqGains[index]
                            property real pendingGain: gain

                            // Process khusus untuk setiap band
                            Process {
                                id: bandProcess

                                property real targetGain: 0

                                command: [
                                    "bash",
                                    "-c",
                                    "SOCKET=\"$XDG_RUNTIME_DIR/EasyEffectsServer\"; " +
                                    "echo 'set_property:output:equalizer:0:left:band" +
                                    eqBandItem.index + "Gain:" + targetGain +
                                    "' | socat - UNIX-CONNECT:\"$SOCKET\"; " +
                                    "echo 'set_property:output:equalizer:0:right:band" +
                                    eqBandItem.index + "Gain:" + targetGain +
                                    "' | socat - UNIX-CONNECT:\"$SOCKET\""
                                ]

                                running: false
                            }

                            // Debounce untuk menghindari terlalu banyak proses
                            Timer {
                                id: bandDebounce

                                interval: 50
                                repeat: false

                                onTriggered: {
                                    if (bandProcess.running) {
                                        restart()
                                        return
                                    }

                                    bandProcess.targetGain = eqBandItem.pendingGain
                                    bandProcess.running = true
                                }
                            }

                            // Frequency label
                            Text {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter

                                text: expandPanel.eqFreqs[index]
                                font.pixelSize: 7
                                color: "#7287fd"
                            }

                            // Slider track
                            Rectangle {
                                id: sliderTrack

                                width: 4
                                height: 120

                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -8

                                radius: 2
                                color: "#1e2030"
                                border.color: "#363a4f"
                                border.width: 1

                                Rectangle {
                                    width: parent.width
                                    radius: 2

                                    color: eqBandItem.gain >= 0
                                        ? Qt.rgba(0.3, 0.5, 1.0, 0.7)
                                        : Qt.rgba(0.8, 0.3, 0.5, 0.7)

                                    height: Math.abs(eqBandItem.gain) / 12 * 60

                                    anchors.bottom: eqBandItem.gain >= 0
                                        ? parent.verticalCenter : undefined

                                    anchors.top: eqBandItem.gain < 0
                                        ? parent.verticalCenter : undefined
                                }
                            }

                            MouseArea {
                                anchors.fill: sliderTrack
                                z: 2

                                onClicked: {
                                    let localY = mouseY

                                    let gain = (
                                        sliderTrack.height / 2 - localY
                                    ) / 60 * 12

                                    gain = Math.max(-12, Math.min(12, gain))

                                    eqBandItem.pendingGain = gain
                                    expandPanel.setEqGain(eqBandItem.index, gain)

                                    bandDebounce.restart()
                                }
                            }

                            // Slider thumb
                            Rectangle {
                                id: sliderThumb

                                width: 14
                                height: 14
                                radius: 7

                                color: thumbMa.containsMouse
                                    ? "#c6a0f6" : "#8aadf4"

                                border.color: "#ffffff"
                                border.width: 1

                                anchors.horizontalCenter: parent.horizontalCenter

                                y: sliderTrack.y +
                                   sliderTrack.height / 2 -
                                   (eqBandItem.gain / 12 * 60) -
                                   height / 2

                                Behavior on y {
                                    NumberAnimation {
                                        duration: 80
                                        easing.type: Easing.OutQuad
                                    }
                                }

                                MouseArea {
                                    id: thumbMa

                                    anchors.fill: parent
                                    hoverEnabled: true

                                    property bool dragging: false

                                    onPressed: {
                                        dragging = true
                                    }

                                    onReleased: {
                                        dragging = false
                                    }

                                    onPositionChanged: {
                                        if (!dragging)
                                            return

                                        let localY = mapToItem(sliderTrack, mouseX, mouseY).y

                                        let gain = (
                                            sliderTrack.height / 2 - localY
                                        ) / 60 * 12

                                        gain = Math.max(-12, Math.min(12, gain))

                                        eqBandItem.pendingGain = gain
                                        expandPanel.setEqGain(eqBandItem.index, gain)

                                        bandDebounce.restart()
                                    }
                                }
                            }

                            // Gain value
                            Text {
                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter

                                text: (eqBandItem.gain >= 0 ? "+" : "") +
                                      eqBandItem.gain.toFixed(1)

                                font.pixelSize: 7

                                color: eqBandItem.gain === 0
                                    ? "#7287fd" : "#c6a0f6"
                            }
                        }
                    }
                }
            }
        }
    }
    Item {
        id: fadeHelper
        Component {
            id: fadeAnimation
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 300 }
        }
    }
}