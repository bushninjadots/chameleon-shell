import QtQuick
import QtQuick.Layouts
import qs.services

// OpticalGaugeWidget — compact HUD.04 // TELEMETRY_DIAL (216px inner width → ~232x130 card).
// Monochrome-friendly (uses only Theme color tokens). Holds SystemStats.users refcount strictly while active.
Item {
    id: root

    property bool active: true
    readonly property bool isAlert: false

    width: 216
    height: col.implicitHeight

    property bool _statsHeld: false
    function _syncStats() {
        if (active && !_statsHeld) { SystemStats.users++; _statsHeld = true }
        else if (!active && _statsHeld) { SystemStats.users--; _statsHeld = false }
    }
    onActiveChanged: _syncStats()
    Component.onCompleted: _syncStats()
    Component.onDestruction: if (_statsHeld) { SystemStats.users--; _statsHeld = false }

    property var cpuHist: []
    property var netHist: []
    readonly property int maxSamples: 36

    readonly property real netNorm: {
        const bps = (NetworkService.rxRate || 0) + (NetworkService.txRate || 0)
        if (bps <= 0) return 0
        return Math.max(0, Math.min(1, Math.log10(1 + bps / 1024.0) / 4.0))
    }

    function fmtTotalRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + "M/s"
        if (b >= 1024) return (b / 1024).toFixed(0) + "K/s"
        return Math.round(b) + "B/s"
    }

    Timer {
        interval: 1000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const c = root.cpuHist.slice()
            c.push(Math.max(0, Math.min(1, SystemStats.cpu)))
            if (c.length > root.maxSamples) c.shift()
            root.cpuHist = c

            const n = root.netHist.slice()
            n.push(root.netNorm)
            if (n.length > root.maxSamples) n.shift()
            root.netHist = n

            dialCanvas.requestPaint()
            traceCanvas.requestPaint()
        }
    }

    Connections {
        target: Theme
        function onSignalChanged() { dialCanvas.requestPaint(); traceCanvas.requestPaint() }
        function onNominalChanged() { dialCanvas.requestPaint(); traceCanvas.requestPaint() }
        function onHairlineChanged() { dialCanvas.requestPaint(); traceCanvas.requestPaint() }
    }

    component Mono: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Bold
        font.letterSpacing: 0.4
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            // Compact 68x68 circular optical dial
            Item {
                implicitWidth: 68
                implicitHeight: 68

                Canvas {
                    id: dialCanvas
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = width, h = height
                        const cx = Math.round(w / 2), cy = Math.round(h / 2)
                        const rOuter = Math.min(w, h) / 2 - 2
                        const rCpu = rOuter - 5
                        const rNet = rOuter - 10
                        const startA = Math.PI * 0.75
                        const sweepA = Math.PI * 1.5

                        ctx.strokeStyle = Theme.hairline
                        ctx.lineWidth = 1
                        for (let i = 0; i <= 20; i++) {
                            const a = startA + (i / 20) * sweepA
                            const len = (i % 5 === 0) ? 3.5 : 2
                            ctx.beginPath()
                            ctx.moveTo(cx + Math.cos(a) * (rOuter - len), cy + Math.sin(a) * (rOuter - len))
                            ctx.lineTo(cx + Math.cos(a) * rOuter, cy + Math.sin(a) * rOuter)
                            ctx.stroke()
                        }

                        ctx.lineCap = "butt"
                        ctx.strokeStyle = Theme.elevated
                        ctx.lineWidth = 2.5
                        ctx.beginPath(); ctx.arc(cx, cy, rCpu, startA, startA + sweepA); ctx.stroke()

                        ctx.lineWidth = 1.5
                        ctx.beginPath(); ctx.arc(cx, cy, rNet, startA, startA + sweepA); ctx.stroke()

                        const cpuVal = Math.max(0, Math.min(1, SystemStats.cpu))
                        if (cpuVal > 0.005) {
                            ctx.strokeStyle = Theme.signal
                            ctx.lineWidth = 2.5
                            ctx.beginPath(); ctx.arc(cx, cy, rCpu, startA, startA + sweepA * cpuVal); ctx.stroke()
                        }

                        const netVal = root.netNorm
                        if (netVal > 0.005) {
                            ctx.strokeStyle = Theme.nominal
                            ctx.lineWidth = 1.5
                            ctx.beginPath(); ctx.arc(cx, cy, rNet, startA, startA + sweepA * netVal); ctx.stroke()
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Math.round(SystemStats.cpu * 100) + "%"
                        font.pixelSize: Theme.sizeMd
                    }
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "CPU"
                        color: Theme.muted
                    }
                }
            }

            // Compact scrolling oscilloscope trace
            Item {
                Layout.fillWidth: true
                implicitHeight: 68

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                Canvas {
                    id: traceCanvas
                    anchors.fill: parent
                    anchors.margins: 3
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = width, h = height
                        if (w <= 0 || h <= 0) return

                        ctx.strokeStyle = Theme.hairline
                        ctx.globalAlpha = 0.3
                        ctx.lineWidth = 1
                        for (let g = 1; g < 4; g++) {
                            const y = Math.round((h * g) / 4) + 0.5
                            ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke()
                        }
                        ctx.globalAlpha = 1.0

                        function drawSeries(arr, strokeCol, lw) {
                            if (!arr || arr.length < 2) return
                            const stepX = w / (root.maxSamples - 1)
                            const offset = (root.maxSamples - arr.length) * stepX
                            ctx.strokeStyle = strokeCol
                            ctx.lineWidth = lw
                            ctx.beginPath()
                            for (let i = 0; i < arr.length; i++) {
                                const px = offset + i * stepX
                                const py = h - 1.5 - arr[i] * (h - 3)
                                if (i === 0) ctx.moveTo(px, py)
                                else ctx.lineTo(px, py)
                            }
                            ctx.stroke()
                        }

                        drawSeries(root.netHist, Theme.nominal, 1.0)
                        drawSeries(root.cpuHist, Theme.signal, 1.5)
                    }
                }

                Mono {
                    x: 4; y: 3
                    text: "36s"
                    color: Theme.muted
                    font.weight: Font.Medium
                }
            }
        }

        // Bottom live legend
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Row {
                spacing: 4
                Rectangle { width: 5; height: 5; anchors.verticalCenter: parent.verticalCenter; color: Theme.signal }
                Mono { text: "CPU " + Math.round(SystemStats.cpu * 100) + "%"; color: Theme.textSecondary }
            }
            Item { Layout.fillWidth: true }
            Row {
                spacing: 4
                Rectangle { width: 5; height: 5; anchors.verticalCenter: parent.verticalCenter; color: Theme.nominal }
                Mono {
                    text: "NET " + root.fmtTotalRate((NetworkService.rxRate || 0) + (NetworkService.txRate || 0))
                    color: Theme.textSecondary
                }
            }
        }
    }
}
