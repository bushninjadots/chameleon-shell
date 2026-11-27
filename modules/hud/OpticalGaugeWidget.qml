import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services

// OpticalGaugeWidget — HUD.04 // TELEMETRY_SCALE (frame id: optical_gauge, <= 240x150 in HudFrame).
// Ported from geo-odradek left_vernier.wgsl (3-band vertical architectural micrometer + graduated ticks)
// and odradek_hud.wgsl (6-blade mechanical aperture reticle), paired with a live 36s CPU/NET oscilloscope.
// Pure Canvas using Theme tokens only (no WGSL at runtime). Holds SystemStats.users only while active.
Item {
    id: root

    property bool active: true
    property string accentName: ""
    property color accentColor: Theme.signal
    readonly property bool isAlert: SystemStats.cpuTemp > 85
    onAccentColorChanged: { vernierCanvas.requestPaint(); scopeCanvas.requestPaint() }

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

    readonly property var batt: UPower.displayDevice
    readonly property real battPct: batt && batt.isPresent
                                  ? Math.max(0, Math.min(1, batt.percentage > 1 ? batt.percentage / 100 : batt.percentage))
                                  : 1.0
    readonly property real heat: Math.max(0, Math.min(1, (Math.max(SystemStats.cpu, SystemStats.mem) - 0.75) / 0.25))

    // Log-normalized network activity 0..1 (1 KB/s .. 10 MB/s)
    readonly property real netNorm: {
        const bps = (NetworkService.rxRate || 0) + (NetworkService.txRate || 0)
        if (bps <= 0) return 0
        return Math.max(0, Math.min(1, Math.log10(1 + bps / 1024.0) / 4.0))
    }
    readonly property real combinedLoad: Math.max(0, Math.min(1, SystemStats.cpu * 0.65 + netNorm * 0.35))

    // Smooth aperture rotation angle (advances slightly on load activity, never runs a 60fps idle loop)
    property real apertureRot: 0
    property var cpuHist: []
    property var netHist: []
    readonly property int maxSamples: 36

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

            // Advance aperture angle proportional to live activity
            root.apertureRot = (root.apertureRot + 0.08 + root.combinedLoad * 0.35) % (Math.PI * 2)

            vernierCanvas.requestPaint()
            scopeCanvas.requestPaint()
        }
    }

    Connections {
        target: Theme
        function onSignalChanged() { vernierCanvas.requestPaint(); scopeCanvas.requestPaint() }
        function onNominalChanged() { vernierCanvas.requestPaint(); scopeCanvas.requestPaint() }
        function onHairlineChanged() { vernierCanvas.requestPaint(); scopeCanvas.requestPaint() }
        function onTextChanged() { vernierCanvas.requestPaint(); scopeCanvas.requestPaint() }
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
            spacing: 5

            // ── Left: 24px Vertical Vernier Micrometer (ported from left_vernier.wgsl) ──────────────
            Item {
                implicitWidth: 24
                implicitHeight: 72

                Canvas {
                    id: vernierCanvas
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = Math.round(width)
                        const h = Math.round(height)
                        if (w <= 0 || h <= 0) return

                        const cpu = Math.max(0, Math.min(1, SystemStats.cpu))
                        const mem = Math.max(0, Math.min(1, SystemStats.mem))
                        const bat = root.battPct
                        const net = root.netNorm
                        const needleVal = root.combinedLoad

                        // Chassis base
                        ctx.fillStyle = Theme.base
                        ctx.fillRect(0, 0, w, h)

                        // Helper to draw segmented micrometer vertical column filling upward
                        function drawSegCol(x, yTop, yBot, colW, val, fillColor, segStep) {
                            const bandH = yBot - yTop
                            for (let py = yBot - segStep + 1; py >= yTop; py -= segStep) {
                                const u = (yBot - py) / bandH
                                ctx.fillStyle = (u <= val) ? fillColor : Theme.elevated
                                ctx.globalAlpha = (u <= val) ? 0.92 : 0.4
                                ctx.fillRect(x, Math.round(py), colW, Math.max(1, segStep - 1))
                            }
                            ctx.globalAlpha = 1.0
                        }

                        // Band 1: Upper [0.03..0.31] — CPU (left) + MEM (right) + RAM hairline marker
                        const b1Top = Math.round(h * 0.03), b1Bot = Math.round(h * 0.31)
                        drawSegCol(3, b1Top, b1Bot, 4, cpu, root.isAlert ? Theme.warning : root.accentColor, 3)
                        drawSegCol(8, b1Top, b1Bot, 4, mem, Theme.textSecondary, 3)
                        const memY = Math.round(b1Bot - mem * (b1Bot - b1Top)) + 0.5
                        ctx.strokeStyle = Theme.text
                        ctx.globalAlpha = 0.85
                        ctx.lineWidth = 1
                        ctx.beginPath(); ctx.moveTo(2, memY); ctx.lineTo(13, memY); ctx.stroke()
                        ctx.globalAlpha = 1.0

                        // Band 2: Middle [0.36..0.64] — vernier calibration field + active 2px load needle
                        const b2Top = Math.round(h * 0.36), b2Bot = Math.round(h * 0.64)
                        for (let py = b2Bot - 2; py >= b2Top; py -= 3) {
                            ctx.fillStyle = Theme.elevated
                            ctx.globalAlpha = 0.45
                            ctx.fillRect(3, Math.round(py), 9, 2)
                        }
                        ctx.globalAlpha = 1.0
                        const needleY = Math.round(b2Bot - needleVal * (b2Bot - b2Top))
                        ctx.fillStyle = root.accentColor
                        ctx.fillRect(2, needleY - 1, 13, 2)
                        ctx.fillStyle = Theme.text
                        ctx.fillRect(11, needleY - 1, 4, 2)

                        // Band 3: Lower [0.69..0.97] — BAT (left) + NET (right)
                        const b3Top = Math.round(h * 0.69), b3Bot = Math.round(h * 0.97)
                        drawSegCol(3, b3Top, b3Bot, 4, bat, bat < 0.15 ? Theme.warning : Theme.nominal, 3)
                        drawSegCol(8, b3Top, b3Bot, 4, net, Theme.nominal, 3)

                        // Band separator hairlines at 33.5% and 66.5%
                        ctx.strokeStyle = root.accentColor
                        ctx.globalAlpha = 0.7
                        ctx.lineWidth = 1
                        const sep1 = Math.round(h * 0.335) + 0.5
                        const sep2 = Math.round(h * 0.665) + 0.5
                        ctx.beginPath()
                        ctx.moveTo(2, sep1); ctx.lineTo(w - 2, sep1)
                        ctx.moveTo(2, sep2); ctx.lineTo(w - 2, sep2)
                        ctx.stroke()
                        ctx.globalAlpha = 1.0

                        // Graduated 1px micrometer ticks along right edge (x = 15..23)
                        for (let y = 2; y < h - 1; y += 4) {
                            const major = (y % 20 === 2)
                            ctx.strokeStyle = major ? Theme.textSecondary : Theme.hairline
                            ctx.globalAlpha = major ? 0.85 : 0.7
                            ctx.beginPath()
                            ctx.moveTo(w - (major ? 8 : 4), y + 0.5)
                            ctx.lineTo(w - 1, y + 0.5)
                            ctx.stroke()
                        }
                        ctx.globalAlpha = 1.0

                        // 1px chassis outline
                        ctx.strokeStyle = Theme.hairline
                        ctx.lineWidth = 1
                        ctx.strokeRect(0.5, 0.5, w - 1, h - 1)
                    }
                }
            }

            // ── Right: Oscilloscope Trace + Odradek 6-Blade Aperture Reticle (odradek_hud.wgsl) ────
            Item {
                Layout.fillWidth: true
                implicitHeight: 72

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                Canvas {
                    id: scopeCanvas
                    anchors.fill: parent
                    anchors.margins: 3
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        const w = Math.round(width)
                        const h = Math.round(height)
                        if (w <= 0 || h <= 0) return

                        // Subtle oscilloscope calibration grid
                        ctx.strokeStyle = Theme.hairline
                        ctx.globalAlpha = 0.28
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

                        // Right-edge graduated vernier reference ticks inside scope
                        ctx.strokeStyle = Theme.hairline
                        ctx.globalAlpha = 0.55
                        for (let ty = 4; ty < h; ty += 8) {
                            const len = (ty % 16 === 4) ? 5 : 2.5
                            ctx.beginPath(); ctx.moveTo(w - len, ty + 0.5); ctx.lineTo(w, ty + 0.5); ctx.stroke()
                        }
                        ctx.globalAlpha = 1.0

                        function drawSeries(arr, strokeCol, lw) {
                            if (!arr || arr.length < 2) return
                            const stepX = (w - 6) / (root.maxSamples - 1)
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
                            // Live needle pip at rightmost sample
                            const lastY = Math.round(h - 2 - arr[arr.length - 1] * (h - 4))
                            ctx.fillStyle = strokeCol
                            ctx.fillRect(w - 5, lastY - 1, 4, 2)
                        }

                        drawSeries(root.netHist, Theme.nominal, 1.0)
                        drawSeries(root.cpuHist, root.isAlert ? Theme.warning : root.accentColor, 1.5)

                        // Odradek 6-blade mechanical aperture reticle (top-right corner, ported from odradek_hud.wgsl)
                        const cx = w - 16
                        const cy = 14
                        const ringR = 10.5
                        const blades = 6
                        const seg = (Math.PI * 2) / blades
                        const rot = root.apertureRot
                        const closure = Math.max(0, Math.min(1, root.combinedLoad))
                        const inner = Math.max(1.8, 6.2 - closure * 4.4)
                        const halfEdge = inner * Math.tan(seg * 0.5)
                        const maxT = Math.sqrt(Math.max(0, ringR * ringR - inner * inner))

                        const reticleCol = root.heat > 0.25 ? Theme.warning
                                         : (root.combinedLoad > 0.5 ? root.accentColor : Theme.textSecondary)

                        // Faint blade fill inside outer ring
                        ctx.fillStyle = Theme.surface
                        ctx.globalAlpha = 0.55
                        ctx.beginPath(); ctx.arc(cx, cy, ringR, 0, Math.PI * 2); ctx.fill()

                        // Outer ring
                        ctx.strokeStyle = reticleCol
                        ctx.globalAlpha = 0.85
                        ctx.lineWidth = 1
                        ctx.beginPath(); ctx.arc(cx, cy, ringR, 0, Math.PI * 2); ctx.stroke()

                        // 6 inner polygon edges + tangent blade seams extending to outer ring
                        ctx.beginPath()
                        for (let k = 0; k < blades; k++) {
                            const th = rot + (k + 0.5) * seg
                            const nx = Math.cos(th), ny = Math.sin(th)
                            const tx = -ny, ty = nx
                            // Opening polygon edge from -halfEdge to +halfEdge, continued as blade seam to +maxT
                            const x0 = cx + nx * inner - tx * halfEdge
                            const y0 = cy + ny * inner - ty * halfEdge
                            const x1 = cx + nx * inner + tx * maxT
                            const y1 = cy + ny * inner + ty * maxT
                            ctx.moveTo(x0, y0)
                            ctx.lineTo(x1, y1)
                        }
                        ctx.stroke()
                        ctx.globalAlpha = 1.0
                    }
                }

                Mono {
                    x: 5; y: 3
                    text: "SCALE // 36s"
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
                Rectangle { width: 5; height: 5; anchors.verticalCenter: parent.verticalCenter; color: root.isAlert ? Theme.warning : root.accentColor }
                Mono { text: "CPU " + Math.round(SystemStats.cpu * 100) + "%"; color: Theme.textSecondary }
            }

            Mono {
                text: "MEM " + Math.round(SystemStats.mem * 100) + "%"
                color: Theme.muted
                font.weight: Font.Medium
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 4
                Rectangle { width: 5; height: 5; anchors.verticalCenter: parent.verticalCenter; color: Theme.nominal }
                Mono {
                    text: root.fmtTotalRate((NetworkService.rxRate || 0) + (NetworkService.txRate || 0))
                    color: Theme.textSecondary
                }
            }
        }
    }
}
