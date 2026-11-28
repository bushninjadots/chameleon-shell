import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// ScreenBezelLayer (CHAM-21) — GPU-accelerated 4-edge architectural viewport bezel via QtQuick.Shapes.
PanelWindow {
    id: bezelWin

    readonly property var bcfg: (ShellState.geometry && ShellState.geometry.bezel) || ({})
    readonly property string mode: bcfg.mode || "off"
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

    readonly property real topInset: ShellState.topBarReservedHeight > 0 ? Math.min(bw, 4) : bw
    readonly property real botInset: ShellState.bottomBarReservedHeight > 0 ? Math.min(bw, 4) : bw

    readonly property real x0: bw
    readonly property real y0: topInset
    readonly property real x1: Math.max(x0 + 20, width - bw)
    readonly property real y1: Math.max(y0 + 20, height - botInset)
    readonly property real iw: x1 - x0
    readonly property real ih: y1 - y0
    readonly property real effCh: Math.min(innerCh, Math.min(iw, ih) * 0.2)
    readonly property real effR: effCh > 0 ? 0 : Math.min(innerR, Math.min(iw, ih) * 0.2)

    function innerCutoutSvg() {
        if (iw <= 20 || ih <= 20) return ""
        const f = v => Math.round(v * 100) / 100
        if (effCh > 0) {
            return "M " + f(x0 + effCh) + " " + f(y0) +
                   " L " + f(x1 - effCh) + " " + f(y0) +
                   " L " + f(x1) + " " + f(y0 + effCh) +
                   " L " + f(x1) + " " + f(y1 - effCh) +
                   " L " + f(x1 - effCh) + " " + f(y1) +
                   " L " + f(x0 + effCh) + " " + f(y1) +
                   " L " + f(x0) + " " + f(y1 - effCh) +
                   " L " + f(x0) + " " + f(y0 + effCh) + " Z"
        }
        if (effR > 0) {
            return "M " + f(x0 + effR) + " " + f(y0) +
                   " L " + f(x1 - effR) + " " + f(y0) +
                   " Q " + f(x1) + " " + f(y0) + " " + f(x1) + " " + f(y0 + effR) +
                   " L " + f(x1) + " " + f(y1 - effR) +
                   " Q " + f(x1) + " " + f(y1) + " " + f(x1 - effR) + " " + f(y1) +
                   " L " + f(x0 + effR) + " " + f(y1) +
                   " Q " + f(x0) + " " + f(y1) + " " + f(x0) + " " + f(y1 - effR) +
                   " L " + f(x0) + " " + f(y0 + effR) +
                   " Q " + f(x0) + " " + f(y0) + " " + f(x0 + effR) + " " + f(y0) + " Z"
        }
        return "M " + f(x0) + " " + f(y0) + " L " + f(x1) + " " + f(y0) +
               " L " + f(x1) + " " + f(y1) + " L " + f(x0) + " " + f(y1) + " Z"
    }

    function outerRingSvg() {
        if (width <= 0 || height <= 0 || bw <= 0) return ""
        return "M 0 0 L " + width + " 0 L " + width + " " + height + " L 0 " + height + " Z " + innerCutoutSvg()
    }

    visible: active
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-bezel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillRule: ShapePath.OddEvenFill
            fillColor: Theme.base
            strokeColor: "transparent"
            PathSvg { path: bezelWin.outerRingSvg() }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.hairline
            strokeWidth: 1
            PathSvg { path: bezelWin.innerCutoutSvg() }
        }
    }

    Repeater {
        model: bezelWin.vernier ? Math.max(0, Math.floor((bezelWin.ih - 96) / 24)) : 0
        Item {
            required property int index
            readonly property real tickY: bezelWin.y0 + 48 + index * 24
            readonly property bool major: (Math.round(tickY - bezelWin.y0) % 96) === 0
            readonly property real tickLen: major ? Math.min(bezelWin.bw - 3, 6) : Math.min(bezelWin.bw - 5, 3)

            Rectangle {
                visible: parent.tickLen > 1
                x: bezelWin.x0 - 1 - parent.tickLen
                y: parent.tickY
                width: parent.tickLen; height: 1
                color: Theme.muted; opacity: 0.45
            }
            Rectangle {
                visible: parent.tickLen > 1
                x: bezelWin.x1 + 1
                y: parent.tickY
                width: parent.tickLen; height: 1
                color: Theme.muted; opacity: 0.45
            }
        }
    }

    CornerBrackets {
        visible: bezelWin.vernier && bezelWin.mode === "cockpit"
        x: bezelWin.x0 - 2
        y: bezelWin.y0 - 2
        width: bezelWin.iw + 4
        height: bezelWin.ih + 4
        bracketSize: 14
        strokeWidth: 1.5
        chamfer: 0
        color: Theme.signal
        opacity: 0.85
    }
}
