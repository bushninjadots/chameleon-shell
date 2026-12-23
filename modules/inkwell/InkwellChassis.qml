import QtQuick
import QtQuick.Shapes
import qs.services
import "Inkwell.js" as I

// InkwellChassis — the body the ink sits in: a circle with the lists' panel growing from its side, and the well's floor.
Shape {
    id: body
    required property var host
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true
    // the same border as the bar's own panels
    readonly property var line: Theme.barPopoutStroke({ barId: ShellState.bar("top").enabled === false ? "bottom" : "top" }, null)
    ShapePath {
        strokeWidth: body.line.on ? body.line.width : -1
        strokeColor: body.line.color
        fillColor: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.97)
        PathSvg { path: I.bodyPath(body.host.cx, body.host.cy, body.host.rc, body.host.ext, body.host.half, body.host.grow > 0.6 ? body.host.wide : 0, body.host.flip) }
    }
    ShapePath {
        strokeWidth: 0
        strokeColor: "transparent"
        fillColor: Theme.base
        PathAngleArc { centerX: body.host.cx; centerY: body.host.cy; radiusX: body.host.r * 1.02; radiusY: body.host.r * 1.02; startAngle: 0; sweepAngle: 360 }
    }
}
