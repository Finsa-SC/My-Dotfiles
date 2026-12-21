import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import "../theme" as Theme

PanelWindow {
    id: root

    anchors { bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    implicitHeight: (everOpened && (_open || slidingContainer.y < panelHeight))
                   ? panelHeight + tabHeight : 0

    WlrLayershell.layer: WlrLayershell.Overlay
    WlrLayershell.keyboardFocus: root._open
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    property bool everOpened: false
    property bool _open: false

    readonly property int panelHeight: 260
    readonly property int tabHeight: 44

    property int pollInterval: 2000
    readonly property var pollIntervalOptions: [
        { label: "1s", value: 1000 },
        { label: "2s", value: 2000 },
        { label: "5s", value: 5000 },
        { label: "10s", value: 10000 },
        { label: "30s", value: 30000 }
    ]

    function open() {
        everOpened = true
        _open = true
    }

    function close() {
        _open = false
    }

    function toggle() {
        _open ? close() : open()
    }

    visible: !Theme.State.expoMode && everOpened

    // ---------------------------------------------------------------------
    // System data
    // ---------------------------------------------------------------------
    property int cpuPct: 0
    property var coreData: []
    property int ramPct: 0
    property real ramUsedGb: 0
    property int ramTotalGb: 0
    property int diskPct: 0
    property int swapPct: 0
    property real loadAvg: 0
    property string uptime: "..."
    property int procs: 0
    property string kernelVer: "..."
    property int netUp: 0
    property int netDown: 0
    property int activeTcp: 0
    property string iface: "..."
    property bool wifiOn: false
    property int batPct: -1
    property string batStatus: "..."
    property int tmpCpu: 0
    property int tmpGpu: 0
    property int diskRead: 0
    property int diskWrite: 0

    Behavior on cpuPct  { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
    Behavior on ramPct  { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
    Behavior on diskPct { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
    Behavior on swapPct { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }

    // Previous cumulative counters. These stay bounded and are replaced
    // on every poll; they are not appended to indefinitely.
    property real prevCpuTotal: -1
    property real prevCpuIdle: -1
    property var prevCoreTotal: []
    property var prevCoreIdle: []
    property real prevNetRx: -1
    property real prevNetTx: -1
    property real prevDiskRead: -1
    property real prevDiskWrite: -1

    function clampPct(value) {
        return Math.max(0, Math.min(100, Math.round(value)))
    }

    function updateCpu(total, idle) {
        if (prevCpuTotal >= 0 && total > prevCpuTotal) {
            var totalDelta = total - prevCpuTotal
            var idleDelta = idle - prevCpuIdle
            cpuPct = clampPct((totalDelta - idleDelta) / totalDelta * 100)
        }
        prevCpuTotal = total
        prevCpuIdle = idle
    }

    function updateCore(index, total, idle, result) {
        var oldTotal = prevCoreTotal[index]
        var oldIdle = prevCoreIdle[index]
        var value = 0

        if (oldTotal !== undefined && total > oldTotal) {
            var totalDelta = total - oldTotal
            var idleDelta = idle - oldIdle
            value = clampPct((totalDelta - idleDelta) / totalDelta * 100)
        }

        prevCoreTotal[index] = total
        prevCoreIdle[index] = idle
        result.push(value)
    }

    function updateNetwork(rx, tx, name) {
        if (prevNetRx >= 0 && rx >= prevNetRx && tx >= prevNetTx) {
            // Poll interval is 2 seconds. Convert bytes to KB/s.
            netDown = Math.round((rx - prevNetRx) / 2048)
            netUp = Math.round((tx - prevNetTx) / 2048)
        } else {
            netDown = 0
            netUp = 0
        }

        prevNetRx = rx
        prevNetTx = tx
        iface = name || "..."
    }

    // ---------------------------------------------------------------------
    // One-shot collector. Timer starts a new process only after the
    // previous process has exited. No permanent "while true; sleep" shell.
    // ---------------------------------------------------------------------
    Process {
        id: dataProc
        running: false

        command: ["bash", "-c", `
            set +e

            awk '
                /^cpu / {
                    idle=$5+$6
                    total=0
                    for (i=2; i<=NF; i++) total+=$i
                    printf "CPU %.0f %.0f\\n", total, idle
                }
                /^cpu[0-9]+ / {
                    idle=$5+$6
                    total=0
                    for (i=2; i<=NF; i++) total+=$i
                    printf "CORE %.0f %.0f\\n", total, idle
                }
            ' /proc/stat

            awk '
                /^MemTotal:/ { total=$2 }
                /^MemAvailable:/ { available=$2 }
                /^SwapTotal:/ { stotal=$2 }
                /^SwapFree:/ { sfree=$2 }
                END {
                    printf "MEM %.0f %.0f\\n", total*1024, (total-available)*1024
                    if (stotal > 0)
                        printf "SWAP %.0f %.0f\\n", stotal*1024, (stotal-sfree)*1024
                    else
                        print "SWAP 0 0"
                }
            ' /proc/meminfo

            awk '
                $3 == "nvme0n1" || $3 == "sda" || $3 == "vda" {
                    read += $6
                    write += $10
                }
                END { printf "DISKIO %.0f %.0f\\n", read, write }
            ' /proc/diskstats

            df -P / | awk 'NR==2 { gsub(/%/, "", $5); printf "DISK %s\\n", $5 }'

            awk '{ printf "LOAD %s\\nPROCS %s\\n", $1, $4 }' /proc/loadavg
            uptime -p 2>/dev/null | sed 's/^up /UPTIME /'
            uname -r | awk '{ printf "KERN %s\\n", $1 }'

            ss -H -t state established 2>/dev/null | wc -l | awk '{ printf "TCP %s\\n", $1 }'

            for f in /sys/class/net/*; do
                [ -r "$f/statistics/rx_bytes" ] || continue
                name=$(basename "$f")
                [ "$name" = "lo" ] && continue
                rx=$(cat "$f/statistics/rx_bytes" 2>/dev/null)
                tx=$(cat "$f/statistics/tx_bytes" 2>/dev/null)
                printf "NET %s %s %s\\n" "$name" "$rx" "$tx"
            done

            if command -v nmcli >/dev/null 2>&1; then
                nmcli -t -f WIFI general 2>/dev/null | grep -qi enabled \
                    && echo "WIFI 1" || echo "WIFI 0"
            else
                echo "WIFI 0"
            fi

            if [ -r /sys/class/power_supply/BAT0/capacity ]; then
                printf "BAT %s\\n" "$(cat /sys/class/power_supply/BAT0/capacity)"
                printf "BSTAT %s\\n" "$(cat /sys/class/power_supply/BAT0/status 2>/dev/null)"
            else
                echo "BAT -1"
                echo "BSTAT N/A"
            fi

            for f in /sys/class/hwmon/hwmon*/temp*_input; do
                [ -r "$f" ] || continue
                base=$(basename "$f")
                hw=$(basename "$(dirname "$f")")
                label=$(cat "/sys/class/hwmon/$hw/name" 2>/dev/null)
                value=$(cat "$f" 2>/dev/null)
                case "$label:$base" in
                    *:temp1_input)
                        case "$label" in
                            *cpu*|*k10temp*|*coretemp*|*zenpower*)
                                [ "$value" -gt 0 ] 2>/dev/null && printf "TCPU %s\\n" "$((value / 1000))"
                                ;;
                            *gpu*|*amdgpu*|*nouveau*)
                                [ "$value" -gt 0 ] 2>/dev/null && printf "TGPU %s\\n" "$((value / 1000))"
                                ;;
                        esac
                        ;;
                esac
            done

            echo "TICK"
        `]

        stdout: SplitParser {
            onRead: data => {
                var line = data.trim()
                if (!line) return

                var parts = line.split(/\s+/)
                var key = parts[0]

                if (key === "CPU") {
                    root.updateCpu(Number(parts[1]), Number(parts[2]))

                } else if (key === "CORE") {
                    dataProc.pendingCoreLines.push([
                        Number(parts[1]), Number(parts[2])
                    ])

                } else if (key === "MEM") {
                    var total = Number(parts[1])
                    var used = Number(parts[2])
                    if (total > 0) {
                        root.ramPct = root.clampPct(used / total * 100)
                        root.ramUsedGb = Math.round(used / 1073741824 * 10) / 10
                        root.ramTotalGb = Math.round(total / 1073741824)
                    }

                } else if (key === "SWAP") {
                    var swapTotal = Number(parts[1])
                    var swapUsed = Number(parts[2])
                    root.swapPct = swapTotal > 0
                        ? root.clampPct(swapUsed / swapTotal * 100) : 0

                } else if (key === "DISK") {
                    root.diskPct = root.clampPct(Number(parts[1]))

                } else if (key === "LOAD") {
                    root.loadAvg = Number(parts[1]) || 0

                } else if (key === "PROCS") {
                    root.procs = parseInt(parts[1]) || 0

                } else if (key === "UPTIME") {
                    root.uptime = line.substring(7)
                        .replace(/hours?/g, "h")
                        .replace(/minutes?/g, "m")
                        .replace(/days?/g, "d")

                } else if (key === "KERN") {
                    root.kernelVer = parts[1] || "..."

                } else if (key === "TCP") {
                    root.activeTcp = parseInt(parts[1]) || 0

                } else if (key === "NET") {
                    dataProc.netRx += Number(parts[2]) || 0
                    dataProc.netTx += Number(parts[3]) || 0
                    if (!dataProc.netIface && parts[1] !== "lo")
                        dataProc.netIface = parts[1]

                } else if (key === "WIFI") {
                    root.wifiOn = parts[1] === "1"

                } else if (key === "BAT") {
                    var battery = parseInt(parts[1])
                    if (battery >= 0) root.batPct = battery

                } else if (key === "BSTAT") {
                    root.batStatus = parts[1] || "..."

                } else if (key === "TCPU") {
                    root.tmpCpu = parseInt(parts[1]) || 0

                } else if (key === "TGPU") {
                    root.tmpGpu = parseInt(parts[1]) || 0

                } else if (key === "DISKIO") {
                    var readSectors = Number(parts[1])
                    var writeSectors = Number(parts[2])

                    if (root.prevDiskRead >= 0 && readSectors >= root.prevDiskRead) {
                        root.diskRead = Math.round(
                            (readSectors - root.prevDiskRead) * 512 / 2048
                        )
                        root.diskWrite = Math.round(
                            (writeSectors - root.prevDiskWrite) * 512 / 2048
                        )
                    }

                    root.prevDiskRead = readSectors
                    root.prevDiskWrite = writeSectors

                } else if (key === "TICK") {
                    var cores = []
                    for (var i = 0; i < dataProc.pendingCoreLines.length; i++) {
                        var item = dataProc.pendingCoreLines[i]
                        root.updateCore(i, item[0], item[1], cores)
                    }
                    root.coreData = cores

                    root.updateNetwork(
                        dataProc.netRx,
                        dataProc.netTx,
                        dataProc.netIface
                    )
                    netGraph.appendSample(root.netDown, root.netUp)

                    // Clear per-run temporary values.
                    dataProc.pendingCoreLines = []
                    dataProc.netRx = 0
                    dataProc.netTx = 0
                    dataProc.netIface = ""
                }
            }
        }

        property var pendingCoreLines: []
        property real netRx: 0
        property real netTx: 0
        property string netIface: ""

        onExited: {
            pendingCoreLines = []
            netRx = 0
            netTx = 0
            netIface = ""
        }
    }

    Timer {
        id: pollTimer

        interval: root.pollInterval
        repeat: true
        running: root._open

        onTriggered: {
            if (!dataProc.running) {
                dataProc.pendingCoreLines = []
                dataProc.netRx = 0
                dataProc.netTx = 0
                dataProc.netIface = ""

                dataProc.running = true
            }
        }

        // Ketika panel ditutup, hentikan proses yang sedang berjalan.
        onRunningChanged: {
            if (!running) {
                if (dataProc.running)
                    dataProc.running = false

                if (wifiProc.running)
                    wifiProc.running = false

                dataProc.pendingCoreLines = []
                dataProc.netRx = 0
                dataProc.netTx = 0
                dataProc.netIface = ""
            }
        }
    }

    // ---------------------------------------------------------------------
    // Wi-Fi action
    // ---------------------------------------------------------------------
    Process {
        id: wifiProc
        running: false
        command: ["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"]
    }

    // ---------------------------------------------------------------------
    // Network graph history: fixed-size arrays (40 samples maximum).
    // ---------------------------------------------------------------------
    Item {
        id: netGraph
        property var downHistory: []
        property var upHistory: []
        property real peakVal: 1

        function appendSample(down, up) {
            var downCopy = downHistory.slice(0)
            var upCopy = upHistory.slice(0)

            downCopy.push(down)
            upCopy.push(up)

            if (downCopy.length > 40) downCopy.shift()
            if (upCopy.length > 40) upCopy.shift()

            downHistory = downCopy
            upHistory = upCopy

            var peak = 1
            for (var i = 0; i < downCopy.length; i++)
                peak = Math.max(peak, downCopy[i], upCopy[i])
            peakVal = peak
            graphCanvas.requestPaint()
        }

        Component.onCompleted: {
            var down = []
            var up = []
            for (var i = 0; i < 40; i++) {
                down.push(0)
                up.push(0)
            }
            downHistory = down
            upHistory = up
        }

    }

    // ---------------------------------------------------------------------
    // Sliding panel
    // ---------------------------------------------------------------------
    Item {
        id: slidingContainer
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.panelHeight + root.tabHeight
        y: root._open ? 0 : root.panelHeight

        Behavior on y {
            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
        }

        // Top center tab
        Item {
            id: pullTab
            width: 280
            height: root.tabHeight
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter

            Canvas {
                anchors.fill: parent
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var ramp = 36

                    ctx.beginPath()
                    ctx.moveTo(0, height)
                    ctx.lineTo(ramp, 0)
                    ctx.lineTo(width - ramp, 0)
                    ctx.lineTo(width, height)
                    ctx.closePath()
                    ctx.fillStyle = "#24273a"
                    ctx.fill()

                    ctx.beginPath()
                    ctx.moveTo(0, height)
                    ctx.lineTo(ramp, 0)
                    ctx.lineTo(width - ramp, 0)
                    ctx.lineTo(width, height)
                    ctx.strokeStyle = "#363a4f"
                    ctx.lineWidth = 1.5
                    ctx.stroke()

                    ctx.beginPath()
                    ctx.moveTo(ramp + 6, 4)
                    ctx.lineTo(width - ramp - 6, 4)
                    ctx.strokeStyle = "#0f2a44"
                    ctx.lineWidth = 1
                    ctx.stroke()

                    ctx.strokeStyle = "#2a6aaa"
                    ctx.lineWidth = 1
                    ctx.beginPath()
                    ctx.moveTo(ramp + 2, 2)
                    ctx.lineTo(ramp + 12, 2)
                    ctx.moveTo(ramp + 2, 2)
                    ctx.lineTo(ramp + 2, 10)
                    ctx.moveTo(width - ramp - 2, 2)
                    ctx.lineTo(width - ramp - 12, 2)
                    ctx.moveTo(width - ramp - 2, 2)
                    ctx.lineTo(width - ramp - 2, 10)
                    ctx.stroke()
                }
            }

            Row {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 4
                spacing: 10

                Rectangle {
                    width: 5
                    height: 5
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#8aadf4"
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.2; duration: 600 }
                        NumberAnimation { to: 1; duration: 600 }
                    }
                }

                Text {
                    text: "SYS.DASH"
                    font.pixelSize: 11
                    color: "#1e5a8a"
                    font.letterSpacing: 4
                    font.family: "monospace"
                    font.weight: Font.Bold
                }

                Text {
                    text: root.batPct >= 0 ? root.batPct + "%" : "--"
                    font.pixelSize: 10
                    color: "#2a7acc"
                    font.family: "monospace"
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    width: 5
                    height: 5
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#8aadf4"
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.toggle()
                cursorShape: Qt.PointingHandCursor
            }
        }

        Item {
            id: mainPanel
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: pullTab.bottom
            anchors.bottom: parent.bottom
            clip: true

            Canvas {
                id: topBevel
                anchors.top: parent.top
                width: parent.width
                height: 22

                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var bevel = 22

                    ctx.beginPath()
                    ctx.moveTo(0, height)
                    ctx.lineTo(bevel, 0)
                    ctx.lineTo(width - bevel, 0)
                    ctx.lineTo(width, height)
                    ctx.closePath()
                    ctx.fillStyle = "#24273a"
                    ctx.fill()

                    ctx.beginPath()
                    ctx.moveTo(bevel, 0)
                    ctx.lineTo(width - bevel, 0)
                    ctx.strokeStyle = "#363a4f"
                    ctx.lineWidth = 1.5
                    ctx.stroke()

                    ctx.beginPath()
                    ctx.moveTo(0, height)
                    ctx.lineTo(bevel, 0)
                    ctx.moveTo(width - bevel, 0)
                    ctx.lineTo(width, height)
                    ctx.strokeStyle = "#363a4f"
                    ctx.lineWidth = 1
                    ctx.stroke()
                }
            }

            Rectangle {
                anchors.top: topBevel.bottom
                anchors.topMargin: -1
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                color: "#24273a"
                border.color: "#363a4f"
                border.width: 1

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#a5adcb"
                    opacity: 0.5
                }

                Row {
                    anchors.fill: parent
                    anchors.margins: 16
                    anchors.topMargin: 10
                    spacing: 0

                    // -----------------------------------------------------
                    // LEFT: Wi-Fi
                    // -----------------------------------------------------
                    Column {
                        width: 130
                        height: parent.height
                        spacing: 10

                        Rectangle {
                            width: parent.width
                            height: 62
                            color: root.wifiOn ? "#071a0e" : "#070d1a"
                            border.color: root.wifiOn ? "#a6da95" : "#363a4f"
                            border.width: 1

                            Canvas {
                                anchors.fill: parent
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.beginPath()
                                    ctx.moveTo(width - 10, 0)
                                    ctx.lineTo(width, 10)
                                    ctx.strokeStyle = root.wifiOn ? "#a6da95" : "#363a4f"
                                    ctx.lineWidth = 1
                                    ctx.stroke()
                                    ctx.beginPath()
                                    ctx.moveTo(width - 10, 0)
                                    ctx.lineTo(width, 0)
                                    ctx.lineTo(width, 10)
                                    ctx.closePath()
                                    ctx.fillStyle = "#24273a"
                                    ctx.fill()
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 4

                                Canvas {
                                    width: 36
                                    height: 28
                                    anchors.horizontalCenter: parent.horizontalCenter

                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        var cx = width / 2
                                        var cy = height - 2
                                        var active = root.wifiOn
                                        var arcs = [
                                            { r: 6, sw: 2.5, col: active ? "#a6da95" : "#1a3a2a" },
                                            { r: 13, sw: 2, col: active ? "#1aaa55" : "#112918" },
                                            { r: 20, sw: 1.5, col: active ? "#118844" : "#0a1e12" }
                                        ]

                                        for (var i = 0; i < arcs.length; i++) {
                                            ctx.beginPath()
                                            ctx.arc(cx, cy, arcs[i].r, Math.PI * 1.15, Math.PI * 1.85)
                                            ctx.strokeStyle = arcs[i].col
                                            ctx.lineWidth = arcs[i].sw
                                            ctx.stroke()
                                        }

                                        ctx.beginPath()
                                        ctx.arc(cx, cy, 2.5, 0, Math.PI * 2)
                                        ctx.fillStyle = active ? "#22ff88" : "#1a4a2a"
                                        ctx.fill()
                                    }
                                }

                                Text {
                                    text: root.wifiOn ? "WIFI ON" : "WIFI OFF"
                                    font.pixelSize: 9
                                    color: root.wifiOn ? "#a6da95" : "#2a4a3a"
                                    font.family: "monospace"
                                    font.letterSpacing: 1
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!wifiProc.running) {
                                        wifiProc.command = [
                                            "nmcli", "radio", "wifi",
                                            root.wifiOn ? "off" : "on"
                                        ]
                                        wifiProc.running = true
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 62
                            color: "#070d1a"
                            border.color: "#363a4f"
                            border.width: 1

                            Column {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: root.batPct >= 0 ? root.batPct + "%" : "N/A"
                                    font.pixelSize: 21
                                    color: root.batPct >= 0 && root.batPct < 20
                                           ? "#ed8796" : "#8aadf4"
                                    font.family: "monospace"
                                    font.weight: Font.Bold
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }

                                Text {
                                    text: root.batStatus.toUpperCase()
                                    font.pixelSize: 8
                                    color: "#a5adcb"
                                    font.family: "monospace"
                                    font.letterSpacing: 1
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }
                            }
                        }

                        Column {
                            spacing: 5
                            width: parent.width

                            Text {
                                text: "SYSTEM STATUS"
                                font.pixelSize: 8
                                color: "#a5adcb"
                                font.family: "monospace"
                                font.letterSpacing: 1
                            }

                            Text {
                                text: root.wifiOn ? "● NETWORK READY" : "● WIFI DISABLED"
                                font.pixelSize: 8
                                color: root.wifiOn ? "#a6da95" : "#ed8796"
                                font.family: "monospace"
                            }

                            // Interval input
                            Row {
                                spacing: 6

                                Text {
                                    text: "POLL"
                                    font.pixelSize: 8
                                    color: "#a5adcb"
                                    font.family: "monospace"
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Rectangle {
                                    width: 48
                                    height: 22
                                    color: "#1e2030"
                                    border.color: pollInput.activeFocus ? "#8aadf4" : "#363a4f"
                                    border.width: 1

                                    TextInput {
                                        id: pollInput

                                        anchors.fill: parent
                                        anchors.margins: 4

                                        text: String(root.pollInterval / 1000)

                                        color: "#8aadf4"
                                        font.pixelSize: 9
                                        font.family: "monospace"

                                        horizontalAlignment: TextInput.AlignHCenter
                                        verticalAlignment: TextInput.AlignVCenter

                                        selectByMouse: true
                                        activeFocusOnPress: true
                                        inputMethodHints: Qt.ImhDigitsOnly

                                        validator: DoubleValidator {
                                            bottom: 0.1
                                            top: 300.0
                                            decimals: 2
                                            notation: DoubleValidator.StandardNotation
                                        }

                                        onAccepted: {
                                            var seconds = parseFloat(text)

                                            if (!isNaN(seconds) && seconds >= 0.1 && seconds <= 300)
                                                root.pollInterval = Math.round(seconds * 1000)

                                            text = (root.pollInterval / 1000).toFixed(2)
                                            focus = false
                                        }

                                        onActiveFocusChanged: {
                                            if (!activeFocus)
                                                text = (root.pollInterval / 1000).toString()
                                        }
                                    }
                                }

                                Text {
                                    text: "SEC"
                                    font.pixelSize: 8
                                    color: "#a5adcb"
                                    font.family: "monospace"
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    // Separator
                    Item {
                        width: 20
                        height: parent.height
                        Rectangle {
                            anchors.centerIn: parent
                            width: 1
                            height: parent.height - 16
                            color: "#363a4f"
                        }
                    }

                    // -----------------------------------------------------
                    // CENTER LEFT: CPU gauge and cores
                    // -----------------------------------------------------
                    Column {
                        width: 220
                        height: parent.height
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 90

                            Canvas {
                                anchors.fill: parent
                                property real pct: root.cpuPct / 100
                                onPctChanged: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    var cx = width / 2
                                    var cy = height - 14
                                    var radius = 70
                                    var pct = Math.max(0, Math.min(1, root.cpuPct / 100))

                                    ctx.beginPath()
                                    ctx.arc(cx, cy, radius, Math.PI, 2 * Math.PI)
                                    ctx.strokeStyle = "#363a4f"
                                    ctx.lineWidth = 10
                                    ctx.stroke()

                                    var segments = 24
                                    for (var i = 0; i < segments; i++) {
                                        if (i / segments >= pct) continue
                                        var start = Math.PI + (i / segments) * Math.PI + 0.02
                                        var end = Math.PI + ((i + 1) / segments) * Math.PI - 0.02
                                        var heat = i / segments
                                        var r = Math.round(26 + heat * 180)
                                        var g = Math.round(100 - heat * 80)
                                        var b = Math.round(204 - heat * 180)

                                        ctx.beginPath()
                                        ctx.arc(cx, cy, radius, start, end)
                                        ctx.strokeStyle = "rgb(" + r + "," + g + "," + b + ")"
                                        ctx.lineWidth = 10
                                        ctx.stroke()
                                    }

                                    for (var t = 0; t <= 10; t++) {
                                        var angle = Math.PI + (t / 10) * Math.PI
                                        var inner = t % 5 === 0 ? radius - 14 : radius - 9
                                        ctx.beginPath()
                                        ctx.moveTo(cx + (radius + 2) * Math.cos(angle),
                                                   cy + (radius + 2) * Math.sin(angle))
                                        ctx.lineTo(cx + inner * Math.cos(angle),
                                                   cy + inner * Math.sin(angle))
                                        ctx.strokeStyle = "#363a4f"
                                        ctx.lineWidth = t % 5 === 0 ? 1.5 : 0.8
                                        ctx.stroke()
                                    }

                                    ctx.beginPath()
                                    ctx.arc(cx, cy, radius - 16, 0, Math.PI * 2)
                                    ctx.fillStyle = "#1e2030"
                                    ctx.fill()

                                    var needle = Math.PI + pct * Math.PI
                                    ctx.beginPath()
                                    ctx.moveTo(cx, cy)
                                    ctx.lineTo(cx + (radius - 20) * Math.cos(needle),
                                               cy + (radius - 20) * Math.sin(needle))
                                    ctx.strokeStyle = "#ed8796"
                                    ctx.lineWidth = 2
                                    ctx.stroke()

                                    ctx.beginPath()
                                    ctx.arc(cx, cy, 5, 0, Math.PI * 2)
                                    ctx.fillStyle = "#ed8796"
                                    ctx.fill()
                                }
                            }

                            Column {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 18
                                spacing: 0

                                Text {
                                    text: root.cpuPct + "%"
                                    font.pixelSize: 22
                                    color: "#cad3f5"
                                    font.family: "monospace"
                                    font.weight: Font.Bold
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }

                                Text {
                                    text: "CPU"
                                    font.pixelSize: 9
                                    color: "#a5adcb"
                                    font.family: "monospace"
                                    font.letterSpacing: 3
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }
                            }
                        }

                        Grid {
                            width: parent.width
                            columns: root.coreData.length > 8 ? 2 : 1
                            spacing: 3

                            Repeater {
                                model: root.coreData.length

                                Row {
                                    spacing: 4
                                    width: root.coreData.length > 8
                                           ? (parent.width / 2) - 2 : parent.width

                                    property int coreVal: root.coreData[index] || 0

                                    Text {
                                        text: "C" + index
                                        font.pixelSize: 8
                                        color: "#a5adcb"
                                        width: root.coreData.length > 8 ? 18 : 16
                                        font.family: "monospace"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Item {
                                        width: parent.width
                                               - (root.coreData.length > 8 ? 18 : 16)
                                               - 36
                                        height: 8
                                        anchors.verticalCenter: parent.verticalCenter

                                        Rectangle {
                                            anchors.fill: parent
                                            color: "#1e2030"
                                            border.color: "#363a4f"
                                            border.width: 1
                                        }

                                        Rectangle {
                                            width: parent.width * parent.parent.coreVal / 100
                                            height: parent.height
                                            color: parent.parent.coreVal > 80 ? "#ed8796"
                                                   : parent.parent.coreVal > 50 ? "#eed49f"
                                                   : "#8aadf4"
                                            Behavior on width {
                                                NumberAnimation { duration: 650 }
                                            }
                                        }
                                    }

                                    Text {
                                        text: parent.coreVal + "%"
                                        font.pixelSize: 8
                                        color: "#a5adcb"
                                        width: 28
                                        horizontalAlignment: Text.AlignRight
                                        font.family: "monospace"
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                        }
                    }

                    // Separator
                    Item {
                        width: 20
                        height: parent.height
                        Rectangle {
                            anchors.centerIn: parent
                            width: 1
                            height: parent.height - 16
                            color: "#363a4f"
                        }
                    }

                    // -----------------------------------------------------
                    // CENTER: RAM, temperature, disk and system information
                    // -----------------------------------------------------
                    Column {
                        width: 160
                        height: parent.height
                        spacing: 8

                        Item {
                            width: parent.width
                            height: 100

                            Canvas {
                                anchors.fill: parent
                                property real pct: root.ramPct / 100
                                onPctChanged: requestPaint()

                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    var cx = width / 2
                                    var cy = height / 2 + 10
                                    var radius = 44
                                    var pct = Math.max(0, Math.min(1, root.ramPct / 100))
                                    var start = Math.PI * 0.7
                                    var total = Math.PI * 1.6
                                    var segments = 18

                                    ctx.beginPath()
                                    ctx.arc(cx, cy, radius, start, start + total)
                                    ctx.strokeStyle = "#363a4f"
                                    ctx.lineWidth = 8
                                    ctx.stroke()

                                    for (var i = 0; i < segments; i++) {
                                        if (i / segments >= pct) continue
                                        ctx.beginPath()
                                        ctx.arc(cx, cy, radius,
                                                start + (i / segments) * total + 0.04,
                                                start + ((i + 1) / segments) * total - 0.04)
                                        ctx.strokeStyle = pct > 0.85 ? "#ed8796" : "#a6da95"
                                        ctx.lineWidth = 8
                                        ctx.stroke()
                                    }

                                    ctx.beginPath()
                                    ctx.arc(cx, cy, radius - 12, 0, Math.PI * 2)
                                    ctx.fillStyle = "#1e2030"
                                    ctx.fill()
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 10
                                spacing: 1

                                Text {
                                    text: root.ramPct + "%"
                                    font.pixelSize: 18
                                    color: "#cad3f5"
                                    font.family: "monospace"
                                    font.weight: Font.Bold
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }

                                Text {
                                    text: root.ramUsedGb + "/" + root.ramTotalGb + "GB"
                                    font.pixelSize: 8
                                    color: "#a5adcb"
                                    font.family: "monospace"
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }

                                Text {
                                    text: "MEM"
                                    font.pixelSize: 8
                                    color: "#a5adcb"
                                    font.family: "monospace"
                                    font.letterSpacing: 2
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 4

                            Row {
                                spacing: 6
                                width: parent.width

                                Repeater {
                                    model: [
                                        { lbl: "CPU", val: root.tmpCpu, danger: 85 },
                                        { lbl: "GPU", val: root.tmpGpu, danger: 90 }
                                    ]

                                    Rectangle {
                                        width: (parent.parent.width - 6) / 2
                                        height: 44
                                        color: "#1e2030"
                                        border.color: modelData.val > modelData.danger
                                                      ? "#ed8796" : "#363a4f"
                                        border.width: 1

                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 2

                                            Text {
                                                text: modelData.val > 0 ? modelData.val + "°" : "--"
                                                font.pixelSize: 18
                                                color: modelData.val > modelData.danger
                                                       ? "#ed8796" : "#cc7722"
                                                font.family: "monospace"
                                                font.weight: Font.Bold
                                                anchors.horizontalCenter: parent.horizontalCenter
                                            }

                                            Text {
                                                text: modelData.lbl + ".TMP"
                                                font.pixelSize: 7
                                                color: "#a5adcb"
                                                font.family: "monospace"
                                                font.letterSpacing: 1
                                                anchors.horizontalCenter: parent.horizontalCenter
                                            }
                                        }
                                    }
                                }
                            }

                            Column {
                                width: parent.width
                                spacing: 2

                                Row {
                                    spacing: 4

                                    Text {
                                        text: "DISK"
                                        font.pixelSize: 8
                                        color: "#a5adcb"
                                        font.family: "monospace"
                                        font.letterSpacing: 2
                                    }

                                    Text {
                                        text: root.diskPct + "%"
                                        font.pixelSize: 8
                                        color: "#a5adcb"
                                        font.family: "monospace"
                                    }

                                    Text {
                                        text: " SWAP"
                                        font.pixelSize: 8
                                        color: "#a5adcb"
                                        font.family: "monospace"
                                        font.letterSpacing: 2
                                    }

                                    Text {
                                        text: root.swapPct + "%"
                                        font.pixelSize: 8
                                        color: "#a5adcb"
                                        font.family: "monospace"
                                    }
                                }

                                Item {
                                    width: parent.width
                                    height: 8

                                    Rectangle {
                                        anchors.fill: parent
                                        color: "#1e2030"
                                        border.color: "#363a4f"
                                        border.width: 1
                                    }

                                    Rectangle {
                                        width: parent.width * root.diskPct / 100
                                        height: parent.height
                                        color: "#eed49f"
                                    }
                                }
                            }

                            Row {
                                spacing: 4
                                Text { text: "R"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                Text { text: root.diskRead + " KB/s"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                Text { text: "W"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                Text { text: root.diskWrite + " KB/s"; font.pixelSize: 8; color: "#eed49f"; font.family: "monospace" }
                            }

                            Row {
                                spacing: 8
                                Text { text: "LOAD"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                Text { text: root.loadAvg.toFixed(2); font.pixelSize: 9; color: "#8aadf4"; font.family: "monospace" }
                                Text { text: "UP"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                Text { text: root.uptime; font.pixelSize: 9; color: "#a6da95"; font.family: "monospace" }
                            }

                            Row {
                                spacing: 8
                                Text { text: "PROCS"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                Text { text: root.procs + ""; font.pixelSize: 9; color: "#8aadf4"; font.family: "monospace" }
                                Text { text: "KRN"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                Text { text: root.kernelVer; font.pixelSize: 8; color: "#8aadf4"; font.family: "monospace" }
                            }
                        }
                    }

                    // Separator
                    Item {
                        width: 20
                        height: parent.height
                        Rectangle {
                            anchors.centerIn: parent
                            width: 1
                            height: parent.height - 16
                            color: "#363a4f"
                        }
                    }

                    // -----------------------------------------------------
                    // RIGHT: Network graph and interface information
                    // -----------------------------------------------------
                    Column {
                        width: parent.width - 130 - 220 - 160 - 20 * 3 - 20
                        height: parent.height
                        spacing: 6

                        Item {
                            id: graphArea
                            width: parent.width
                            height: 100

                            Canvas {
                                id: graphCanvas
                                anchors.fill: parent

                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)

                                    var half = width / 2 - 2
                                    var peak = netGraph.peakVal
                                    var down = netGraph.downHistory
                                    var up = netGraph.upHistory
                                    var barW = half / 40

                                    for (var g = 1; g <= 4; g++) {
                                        var y = height - (g / 4) * height
                                        ctx.beginPath()
                                        ctx.moveTo(0, y)
                                        ctx.lineTo(width, y)
                                        ctx.strokeStyle = "#1e2030"
                                        ctx.lineWidth = 1
                                        ctx.stroke()
                                    }

                                    ctx.beginPath()
                                    ctx.moveTo(width / 2, 0)
                                    ctx.lineTo(width / 2, height)
                                    ctx.strokeStyle = "#363a4f"
                                    ctx.lineWidth = 1
                                    ctx.stroke()

                                    for (var i = 0; i < down.length; i++) {
                                        var bh = down[i] > 0
                                                 ? Math.max(1, down[i] / peak * height) : 0
                                        ctx.fillStyle = Qt.rgba(
                                            0.13, 0.4, 0.8,
                                            0.25 + (down[i] / peak) * 0.65
                                        )
                                        ctx.fillRect(i * barW, height - bh,
                                                     Math.max(1, barW - 1), bh)
                                    }

                                    for (var j = 0; j < up.length; j++) {
                                        var uh = up[j] > 0
                                                 ? Math.max(1, up[j] / peak * height) : 0
                                        ctx.fillStyle = Qt.rgba(
                                            0.8, 0.27, 0.13,
                                            0.25 + (up[j] / peak) * 0.65
                                        )
                                        ctx.fillRect(width / 2 + 2 + j * barW,
                                                     height - uh,
                                                     Math.max(1, barW - 1), uh)
                                    }

                                    function rateText(value) {
                                        return value >= 1024
                                               ? (value / 1024).toFixed(1) + "MB/s"
                                               : value + "KB/s"
                                    }

                                    ctx.font = "9px monospace"
                                    ctx.fillStyle = "#8aadf4"
                                    ctx.fillText("▼ " + rateText(root.netDown), 2, 11)
                                    ctx.fillStyle = "#cc4422"
                                    ctx.fillText("▲ " + rateText(root.netUp), width / 2 + 4, 11)

                                    ctx.font = "8px monospace"
                                    ctx.fillStyle = "#363a4f"
                                    ctx.fillText("pk:" + rateText(peak), 2, height - 2)
                                }
                            }
                        }

                        Row {
                            spacing: 10
                            width: parent.width

                            Rectangle {
                                width: 64
                                height: 52
                                color: "#1e2030"
                                border.color: "#363a4f"
                                border.width: 1

                                Canvas {
                                    anchors.fill: parent
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.beginPath()
                                        ctx.moveTo(width - 8, 0)
                                        ctx.lineTo(width, 8)
                                        ctx.strokeStyle = "#363a4f"
                                        ctx.lineWidth = 1
                                        ctx.stroke()
                                        ctx.beginPath()
                                        ctx.moveTo(width - 8, 0)
                                        ctx.lineTo(width, 0)
                                        ctx.lineTo(width, 8)
                                        ctx.closePath()
                                        ctx.fillStyle = "#24273a"
                                        ctx.fill()
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Text {
                                        text: root.activeTcp + ""
                                        font.pixelSize: 20
                                        color: "#8aadf4"
                                        font.family: "monospace"
                                        font.weight: Font.Bold
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }

                                    Text {
                                        text: "CONNS"
                                        font.pixelSize: 7
                                        color: "#a5adcb"
                                        font.family: "monospace"
                                        font.letterSpacing: 2
                                        anchors.horizontalCenter: parent.horizontalCenter
                                    }
                                }
                            }

                            Column {
                                spacing: 5
                                anchors.verticalCenter: parent.verticalCenter

                                Row {
                                    spacing: 5
                                    Text { text: "IFACE"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                    Text { text: root.iface; font.pixelSize: 9; color: "#a5adcb"; font.family: "monospace" }
                                }

                                Row {
                                    spacing: 5
                                    Text { text: "DOWN"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                    Text { text: root.netDown + " KB/s"; font.pixelSize: 9; color: "#8aadf4"; font.family: "monospace" }
                                }

                                Row {
                                    spacing: 5
                                    Text { text: "UP"; font.pixelSize: 8; color: "#a5adcb"; font.family: "monospace" }
                                    Text { text: root.netUp + " KB/s"; font.pixelSize: 9; color: "#eed49f"; font.family: "monospace" }
                                }
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 22
                            color: "#1e2030"
                            border.color: "#363a4f"
                            border.width: 1

                            Row {
                                anchors.centerIn: parent
                                spacing: 8

                                Rectangle {
                                    width: 5
                                    height: 5
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: "#a6da95"
                                }

                                Text {
                                    text: "SYSTEM MONITORING ACTIVE"
                                    font.pixelSize: 9
                                    color: "#a6da95"
                                    font.family: "monospace"
                                    font.letterSpacing: 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component.onDestruction: {
        pollTimer.stop()

        if (dataProc.running)
            dataProc.running = false

        if (wifiProc.running)
            wifiProc.running = false

        dataProc.pendingCoreLines = []
        dataProc.netRx = 0
        dataProc.netTx = 0
        dataProc.netIface = ""
    }
}
