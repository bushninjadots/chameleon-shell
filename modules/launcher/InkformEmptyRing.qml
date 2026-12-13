pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services

Shape {
    id: ring
    required property real radius
    readonly property real radius2: Math.max(1, radius - 5)
    width: radius * 2
    height: width
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true

    ShapePath {
        fillColor: "transparent"
        strokeColor: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.32)
        strokeWidth: 1.5
        capStyle: ShapePath.RoundCap
        PathAngleArc { centerX: ring.radius; centerY: ring.radius; radiusX: ring.radius2; radiusY: ring.radius2; startAngle: 28; sweepAngle: 232 }
    }
    ShapePath {
        fillColor: "transparent"
        strokeColor: Theme.hairline
        strokeWidth: 1
        capStyle: ShapePath.RoundCap
        PathAngleArc { centerX: ring.radius; centerY: ring.radius; radiusX: ring.radius2; radiusY: ring.radius2; startAngle: 274; sweepAngle: 44 }
    }
}
