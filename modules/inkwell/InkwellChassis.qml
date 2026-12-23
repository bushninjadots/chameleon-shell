import QtQuick
import QtQuick.Shapes
import Quickshell.Services.Mpris
import qs.services
import "Inkwell.js" as I

// InkwellChassis — the body the ink sits in (its outlines: Inkwell.js): the plate behind the neck, the big dial with its
// neck and small dial, the glass of both dials, the marks on the plates and the lists' card growing out of the missing quarter. Open, the plates and the
// card let the desktop through; what is drawn or written on them stays solid.
Item {
    id: body
    required property var host
    anchors.fill: parent
    Accessible.ignored: true
    readonly property real cx: body.host.cx
    readonly property real cy: body.host.cy
    readonly property real rc: body.host.rc
    readonly property real cut: body.host.cut
    readonly property real slim: body.host.slim
    // thicker over a wallpaper close to the text's own lightness, so the text stays clear
    readonly property real solid: I.mix(1, I.mix(0.66, 0.87, I.smooth(0.15, 0.6, Theme.inkLuma)), I.clamp(body.host.grow, 0, 1))
    readonly property bool whole: body.cut > 0.98             // the small marks: not while it is a drop
    readonly property real out: body.host.grow > 0.6 ? body.host.wide : 0
    function px(x, y) { return body.cx + y * body.host.hand * body.rc }      // x across the neck, y along it, as in Inkwell.js
    function py(x, y) { return body.cy + x * body.host.vs * body.rc }
    // the same border as the bar's own panels
    readonly property var line: Theme.barPopoutStroke({ barId: ShellState.bar("top").enabled === false ? "bottom" : "top" }, null)
    readonly property real lineW: body.line.on ? body.line.width : -1
    readonly property color mark: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.34)
    component Marks: ShapePath { strokeWidth: 1; strokeColor: body.mark; fillColor: "transparent" }
    component Lamp: ShapePath {                               // a choice that holds: a short arc while off, a whole ring while on
        id: lamp
        property int nth: 0
        property bool on: false
        readonly property real r: body.whole ? body.rc * 0.045 : 0
        strokeWidth: Math.max(1, body.rc * 0.011)
        strokeColor: !body.whole ? "transparent" : lamp.on ? Theme.nominal : body.mark
        fillColor: "transparent"
        PathAngleArc { centerX: body.px(0.42 + lamp.nth * 0.135, 0.14); centerY: body.py(0.42 + lamp.nth * 0.135, 0.14); radiusX: lamp.r; radiusY: lamp.r; startAngle: 120; sweepAngle: lamp.on ? 360 : 250 }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: body.solid
        layer.enabled: body.solid < 1                           // one sheet: no seams where the plates overlap
        layer.smooth: true
        ShapePath {
            strokeWidth: body.lineW
            strokeColor: body.line.color
            fillColor: Theme.elevated
            PathSvg { path: body.cut > 0.02 ? I.backPath(body.cx, body.cy, body.rc, body.cut, body.host.hand, body.host.vs, body.slim) : "" }
        }
        ShapePath {
            strokeWidth: body.lineW
            strokeColor: body.line.color
            fillColor: Theme.surface
            PathSvg { path: I.frontPath(body.cx, body.cy, body.rc, body.cut, body.host.hand, body.host.vs, body.slim) }
        }
        ShapePath {
            strokeWidth: body.out > 0.004 ? body.lineW : -1
            strokeColor: body.line.color
            fillColor: Theme.surface
            PathSvg { path: body.out > 0.004 ? I.cardPath(body.cx, body.cy, body.rc, body.host.far, body.out, body.host.hand, body.host.vs) : "" }
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Theme.base
            PathSvg { path: I.glassPath(body.cx, body.cy, body.host.r * 1.02, body.cut, body.host.hand, body.host.vs) }
        }
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: body.whole ? Theme.base : "transparent"
            PathAngleArc { centerX: body.px(I.FOOT.x, I.footAt(body.slim)); centerY: body.py(I.FOOT.x, 0); radiusX: body.rc * (I.FOOT.glass + 0.015); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        // the volume, in the tube on the neck
        ShapePath {
            id: tube
            readonly property var at: I.tubeAt(body.slim)
            readonly property real level: AudioService.muted ? 0 : I.clamp(AudioService.volume, 0, 1)
            strokeWidth: Math.max(1, body.rc * (tube.at.w - 0.05))
            strokeColor: body.whole && tube.level > 0.005 ? Theme.prismPrimary : "transparent"
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            readonly property real from: body.host.hand > 0 ? tube.at.top + tube.at.w / 2 : tube.at.bottom - tube.at.w / 2      // it fills from the left
            readonly property real to: body.host.hand > 0 ? tube.at.bottom - tube.at.w / 2 : tube.at.top + tube.at.w / 2
            startX: body.px(I.TUBE.x, tube.from); startY: body.py(I.TUBE.x, 0)
            PathLine { x: body.px(I.TUBE.x, I.mix(tube.from, tube.to, tube.level)); y: body.py(I.TUBE.x, 0) }
        }
        Marks { PathSvg { path: body.whole ? I.marksPath(body.cx, body.cy, body.rc, body.host.hand, body.host.vs, body.slim) : "" } }
        Lamp { nth: 0; on: MprisService.shuffle }
        Lamp { nth: 1; on: MprisService.loopStatus !== MprisLoopState.None }
        Lamp { nth: 2; on: MpdService.isMpd && MpdService.liked }
        Lamp { nth: 3; on: InkwellState.sleeping }
    }
}
