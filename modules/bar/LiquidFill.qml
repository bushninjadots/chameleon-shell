import QtQuick
import QtQuick.Shapes
import qs.services

// LiquidFill — Bar Lab's liquid gauge (geometry "liquidGauges"): the chip holds liquid up to `level` (0..1). Its surface
// tilts and wobbles back on a spring when the value changes, when the chip moves in the bar, or when the pointer
// arrives. Zero idle cost: the spring only runs after a kick; reduced motion keeps the surface flat.
Item {
    id: liq
    property real level: 0
    property color tint: Theme.text          // neutral liquid; signal is reserved for focus/selection
    property real alpha: 0.15
    property bool shown: true                 // the module's own condition (setting on, output present, …)
    property real radius: 0
    property Item watch: null                 // the module: its position in the island is watched for movement
    property real slosh: 0                    // -1..1, surface tilt
    readonly property bool on: liq.visible && !Theme.reducedMotion

    function kick(v) {
        if (!liq.on) return
        liq.slosh = Math.max(-1, Math.min(1, liq.slosh + v))
        settle.restart()
    }
    SpringAnimation { id: settle; target: liq; property: "slosh"; to: 0; spring: 4.2; damping: 0.16; epsilon: 0.004 }

    property real _lastLevel: 0
    Component.onCompleted: { liq._lastLevel = liq.level; liq._lastPx = liq.px }
    onLevelChanged: { liq.kick((liq.level - liq._lastLevel) * 6); liq._lastLevel = liq.level }

    readonly property real px: liq.watch ? liq.watch.x + (liq.watch.parent ? liq.watch.parent.x : 0) : 0
    property real _lastPx: 0
    onPxChanged: { const d = liq.px - liq._lastPx; liq._lastPx = liq.px; if (Math.abs(d) < 80) liq.kick(-d / 30) }

    // level surface (y0) tilted by slosh; bottom corners follow the well's radius
    readonly property real y0: liq.height * (1 - Math.max(0, Math.min(1, liq.level)))
    readonly property real tiltPx: liq.slosh * liq.height * 0.32
    readonly property real r: Math.min(liq.radius, liq.height / 2, liq.width / 2)
    visible: liq.shown && liq.level > 0.005
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Qt.rgba(liq.tint.r, liq.tint.g, liq.tint.b, liq.alpha)
            startX: 1; startY: Math.min(liq.height - liq.r, liq.y0 - liq.tiltPx)
            PathQuad { x: Math.max(1, liq.width - 1); y: Math.min(liq.height - liq.r, liq.y0 + liq.tiltPx); controlX: liq.width / 2; controlY: liq.y0 + Math.abs(liq.tiltPx) * 0.6 }
            PathLine { x: Math.max(1, liq.width - 1); y: liq.height - liq.r }
            PathArc { x: Math.max(1, liq.width - Math.max(1, liq.r)); y: liq.height; radiusX: liq.r; radiusY: liq.r }
            PathLine { x: Math.max(1, liq.r); y: liq.height }
            PathArc { x: 1; y: liq.height - liq.r; radiusX: liq.r; radiusY: liq.r }
        }
        // soft meniscus crest layered behind foreground labels via BarWell.underlay
        ShapePath {
            strokeWidth: 1
            strokeColor: Qt.rgba(liq.tint.r, liq.tint.g, liq.tint.b, Math.min(0.45, liq.alpha * 1.45))
            fillColor: "transparent"
            startX: 1; startY: Math.min(liq.height - liq.r, liq.y0 - liq.tiltPx)
            PathQuad { x: Math.max(1, liq.width - 1); y: Math.min(liq.height - liq.r, liq.y0 + liq.tiltPx); controlX: liq.width / 2; controlY: liq.y0 + Math.abs(liq.tiltPx) * 0.6 }
        }
    }
}
