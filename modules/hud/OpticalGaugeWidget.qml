import QtQuick
import QtQuick.Layouts
import qs.services

// OpticalGaugeWidget — HUD.04 // TELEMETRY_DIAL: Canvas circular optical dial + live scrolling CPU/NET trace.
// Monochrome-friendly (uses only Theme color tokens). Holds SystemStats.users refcount strictly while active.
Item {
    id: root

    property bool active: true
    readonly property bool isAlert: false

    width: 276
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

    // Normalized net load 0..1 on log10 scale (1 KB/s..10 MB/s) so both light and heavy traffic stay legible
    readonly property real netNorm: {
        const bps = (NetworkService.rxRate || 0) + (NetworkService.txRate || 0)
        if (bps <= 0) return 0
        return Math.max(0, Math.min(1, Math.log10(1 + bps / 1024.0) / 4.0))
    }

    function fmtTotalRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s"
        if (b >= 1024) return (b / 1024).toFixed(0) + " KB/s"
        return Math.round(b) + " B/s"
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

    // Repaint dial/trace immediately if Theme tokens change (e.g. Matugen / monochrome shift)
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
        font.letterSpacing: 0.5
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Left: Circular optical telemetry dial
            Item {
                implicitWidth: 96
                implicitHeight: 96

                Canvas {
                    id: dialCanvas
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = width, h = height
                        const cx = w / 2, cy = h / 2
                        const rOuter = Math.min(w, h) / 2 - 4
                        const rCpu = rOuter - 7
                        const rNet = rOuter - 15
                        const startA = Math.PI * 0.75
                        const sweepA = Math.PI * 1.5

                        // Outer 24 radial tick marks
                        ctx.strokeStyle = Theme.hairline
                        ctx.lineWidth = 1
                        for (let i = 0; i <= 24; i++) {
                            const a = startA + (i / 24) * sweepA
                            const len = (i % 6 === 0) ? 5 : 2.5
                            ctx.beginPath()
                            ctx.moveTo(cx + Math.cos(a) * (rOuter - len), cy + Math.sin(a) * (rOuter - len))
                            ctx.lineTo(cx + Math.cos(a) * rOuter, cy + Math.sin(a) * rOuter)
                            ctx.stroke()
                        }

                        // Background tracks
                        ctx.lineCap = "butt"
                        ctx.strokeStyle = Theme.elevated
                        ctx.lineWidth = 4
                        ctx.beginPath()
                        ctx.arc(cx, cy, rCpu, startA, startA + sweepA)
                        ctx.stroke()

                        ctx.lineWidth = 2.5
                        ctx.beginPath()
                        ctx.arc(cx, cy, rNet, startA, startA + sweepA)
                        ctx.stroke()

                        // Active CPU arc
                        const cpuVal = Math.max(0, Math.min(1, SystemStats.cpu))
                        if (cpuVal > 0.005) {
                            ctx.strokeStyle = Theme.signal
                            ctx.lineWidth = 4
                            ctx.beginPath()
                            ctx.arc(cx, cy, rCpu, startA, startA + sweepA * cpuVal)
                            ctx.stroke()
                        }

                        // Active NET load arc
                        const netVal = root.netNorm
                        if (netVal > 0.005) {
                            ctx.strokeStyle = Theme.nominal
                            ctx.lineWidth = 2.5
                            ctx.beginPath()
                            ctx.arc(cx, cy, rNet, startA, startA + sweepA * netVal)
                            ctx.stroke()
                        }

                        // Center crosshair reticle
                        ctx.strokeStyle = Theme.hairline
                        ctx.lineWidth = 1
                        ctx.beginPath()
                        ctx.moveTo(cx - 18, cy); ctx.lineTo(cx - 12, cy)
                        ctx.moveTo(cx + 12, cy); ctx.lineTo(cx + 18, cy)
                        ctx.moveTo(cx, cy - 18); ctx.lineTo(cx, cy - 12)
                        ctx.stroke()
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Math.round(SystemStats.cpu * 100) + "%"
                        font.pixelSize: Theme.sizeMd
                    }
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "LOAD"
                        color: Theme.muted
                    }
                }
            }

            // Right: Scrolling CPU + NET trace oscilloscope
            Item {
                Layout.fillWidth: true
                implicitHeight: 96

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                Canvas {
                    id: traceCanvas
                    anchors.fill: parent
                    anchors.margins: 4
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = width, h = height
                        if (w <= 0 || h <= 0) return

                        // Subtle oscilloscope grid
                        ctx.strokeStyle = Theme.hairline
                        ctx.globalAlpha = 0.35
                        ctx.lineWidth = 1
                        for (let g = 1; g < 4; g++) {
                            const y = Math.round((h * g) / 4) + 0.5
                            ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke()
                        }
                        for (let gx = 1; gx < 6; gx++) {
                            const x = Math.round((w * gx) / 6) + 0.5
                            ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke()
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
                                const py = h - 2 - arr[i] * (h - 4)
                                if (i === 0) ctx.moveTo(px, py)
                                else ctx.lineTo(px, py)
                            }
                            ctx.stroke()
                        }

                        drawSeries(root.netHist, Theme.nominal, 1.25)
                        drawSeries(root.cpuHist, Theme.signal, 1.75)
                    }
                }

                Mono {
                    x: 6; y: 4
                    text: "TRACE // 36s"
                    color: Theme.muted
                    font.weight: Font.Medium
                }
            }
        }

        // Bottom live legend
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Row {
                spacing: 4
                Rectangle { width: 6; height: 6; anchors.verticalCenter: parent.verticalCenter; color: Theme.signal }
                Mono { text: "CPU " + Math.round(SystemStats.cpu * 100) + "%"; color: Theme.textSecondary }
            }
            Item { Layout.fillWidth: true }
            Row {
                spacing: 4
                Rectangle { width: 6; height: 6; anchors.verticalCenter: parent.verticalCenter; color: Theme.nominal }
                Mono {
                    text: "NET " + root.fmtTotalRate((NetworkService.rxRate || 0) + (NetworkService.txRate || 0))
                    color: Theme.textSecondary
                }
            }
        }
    }
}
