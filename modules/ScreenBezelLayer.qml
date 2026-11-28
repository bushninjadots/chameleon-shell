import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// ScreenBezelLayer (CHAM-21) — INIR-style continuous 4-edge architectural viewport bezel.
// Wraps the monitor perimeter in Theme.chassisBase with a 1px Theme.strokeHairline inner cutout
// (rounded or 45° chamfered), optional vertical side-rail vernier ticks (0.21 / 0.41 / 0.61 / 0.81),
// and a hollow click-through Region mask so desktop/window input passes straight through.
PanelWindow {
    id: bezelWin

    readonly property var bcfg: (ShellState.geometry && ShellState.geometry.bezel) || ({})
    readonly property string mode: bcfg.mode || "off"      // off | hairline | solid | cockpit
    readonly property bool active: bcfg.enabled === true && mode !== "off"
    readonly property real bw: {
        if (!active) return 0
        if (bcfg.width !== undefined && Number(bcfg.width) > 0) return Math.max(2, Math.min(24, Number(bcfg.width)))
        if (mode === "hairline") return 6
        if (mode === "cockpit") return 18
        return 12
    }
    readonly property real innerR: bcfg.innerRadius !== undefined ? Math.max(0, Math.min(28, Number(bcfg.innerRadius))) : (ShellState.barValue("top", "cornerRadius") || 6)
    readonly property real innerCh: bcfg.innerChamfer !== undefined ? Math.max(0, Math.min(28, Number(bcfg.innerChamfer))) : (ShellState.barValue("top", "chamferSize") || 0)
    readonly property bool vernier: bcfg.vernierTicks !== false && bw >= 8

    // Seamlessly fuse top & bottom inner cutout with active bars (Wayland Top layer already sits between exclusiveZones)
    readonly property real topInset: ShellState.topBarReservedHeight > 0 ? Math.min(bw, 4) : bw
    readonly property real botInset: ShellState.bottomBarReservedHeight > 0 ? Math.min(bw, 4) : bw

    visible: active
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-bezel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Empty Region = 100% click-through to tiled windows and bars underneath
    mask: Region {}

    onBwChanged: bezelCanvas.requestPaint()
    onInnerRChanged: bezelCanvas.requestPaint()
    onInnerChChanged: bezelCanvas.requestPaint()
    onVernierChanged: bezelCanvas.requestPaint()
    onModeChanged: bezelCanvas.requestPaint()
    onWidthChanged: bezelCanvas.requestPaint()
    onHeightChanged: bezelCanvas.requestPaint()

    Connections {
        target: Theme
        enabled: bezelWin.visible
        function onBaseChanged() { bezelCanvas.requestPaint() }
        function onHairlineChanged() { bezelCanvas.requestPaint() }
        function onSignalChanged() { bezelCanvas.requestPaint() }
        function onMutedChanged() { bezelCanvas.requestPaint() }
    }

    Canvas {
        id: bezelCanvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (width <= 0 || height <= 0 || bezelWin.bw <= 0) return

            const b = bezelWin.bw
            const x0 = b
            const y0 = bezelWin.topInset
            const x1 = width - b
            const y1 = height - bezelWin.botInset
            const iw = x1 - x0
            const ih = y1 - y0
            if (iw <= 20 || ih <= 20) return

            const ch = Math.min(bezelWin.innerCh, Math.min(iw, ih) * 0.2)
            const r = ch > 0 ? 0 : Math.min(bezelWin.innerR, Math.min(iw, ih) * 0.2)

            function traceInnerCutout() {
                if (ch > 0) {
                    ctx.moveTo(x0 + ch, y0)
                    ctx.lineTo(x1 - ch, y0)
                    ctx.lineTo(x1, y0 + ch)
                    ctx.lineTo(x1, y1 - ch)
                    ctx.lineTo(x1 - ch, y1)
                    ctx.lineTo(x0 + ch, y1)
                    ctx.lineTo(x0, y1 - ch)
                    ctx.lineTo(x0, y0 + ch)
                    ctx.closePath()
                } else if (r > 0) {
                    ctx.moveTo(x0 + r, y0)
                    ctx.lineTo(x1 - r, y0)
                    ctx.quadraticCurveTo(x1, y0, x1, y0 + r)
                    ctx.lineTo(x1, y1 - r)
                    ctx.quadraticCurveTo(x1, y1, x1 - r, y1)
                    ctx.lineTo(x0 + r, y1)
                    ctx.quadraticCurveTo(x0, y1, x0, y1 - r)
                    ctx.lineTo(x0, y0 + r)
                    ctx.quadraticCurveTo(x0, y0, x0 + r, y0)
                    ctx.closePath()
                } else {
                    ctx.rect(x0, y0, iw, ih)
                }
            }

            // Continuous outer perimeter housing with guaranteed hollow destination-out viewport cutout
            ctx.globalCompositeOperation = "source-over"
            ctx.fillStyle = String(Theme.base)
            ctx.fillRect(0, 0, width, height)

            ctx.globalCompositeOperation = "destination-out"
            ctx.beginPath()
            traceInnerCutout()
            ctx.fillStyle = String(Theme.base)
            ctx.fill()

            ctx.globalCompositeOperation = "source-over"

            // Crisp 1px inner viewport cutout hairline
            ctx.beginPath()
            traceInnerCutout()
            ctx.strokeStyle = String(Theme.hairline)
            ctx.lineWidth = 1
            ctx.stroke()

            // Optional cockpit corner accent clamps & vertical side-rail vernier ticks
            if (bezelWin.vernier) {
                ctx.strokeStyle = String(Theme.muted)
                ctx.globalAlpha = 0.45
                ctx.lineWidth = 1
                ctx.beginPath()
                const step = 24
                for (let y = y0 + 48; y < y1 - 48; y += step) {
                    const maj = ((Math.round(y - y0) % 96) === 0)
                    const len = maj ? Math.min(b - 3, 6) : Math.min(b - 5, 3)
                    if (len > 1) {
                        ctx.moveTo(x0 - 1, y + 0.5)
                        ctx.lineTo(x0 - 1 - len, y + 0.5)
                        ctx.moveTo(x1 + 1, y + 0.5)
                        ctx.lineTo(x1 + 1 + len, y + 0.5)
                    }
                }
                ctx.stroke()

                // Cockpit mode: vermilion accent corner registration ticks
                if (bezelWin.mode === "cockpit") {
                    ctx.globalAlpha = 0.85
                    ctx.strokeStyle = String(Theme.signal)
                    ctx.lineWidth = 1.5
                    const cl = 14
                    ctx.beginPath()
                    // TL
                    ctx.moveTo(x0 - 2, y0 + cl); ctx.lineTo(x0 - 2, y0 - 2); ctx.lineTo(x0 + cl, y0 - 2)
                    // TR
                    ctx.moveTo(x1 - cl, y0 - 2); ctx.lineTo(x1 + 2, y0 - 2); ctx.lineTo(x1 + 2, y0 + cl)
                    // BL
                    ctx.moveTo(x0 - 2, y1 - cl); ctx.lineTo(x0 - 2, y1 + 2); ctx.lineTo(x0 + cl, y1 + 2)
                    // BR
                    ctx.moveTo(x1 - cl, y1 + 2); ctx.lineTo(x1 + 2, y1 + 2); ctx.lineTo(x1 + 2, y1 - cl)
                    ctx.stroke()
                }
                ctx.globalAlpha = 1.0
            }
        }
    }
}
