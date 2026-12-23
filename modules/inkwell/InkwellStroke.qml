import QtQuick
import QtQuick.Shapes
import qs.services

// InkwellStroke — a short brush stroke: which list is on the wheel.
Shape {
    id: stroke
    height: 5
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true
    readonly property real w: Math.max(8, stroke.width)
    ShapePath {
        strokeWidth: 0
        strokeColor: "transparent"
        fillColor: Theme.signal
        PathSvg { path: "M 0 3.4 C %1 0.8 %2 4.2 %3 2 S %4 2.6 %5 3.8 L %6 4.3 C %3 3.4 %2 5 %1 3.7 S 2 5 0 3.4 Z".arg(stroke.w * 0.2).arg(stroke.w * 0.4).arg(stroke.w * 0.62).arg(stroke.w * 0.9).arg(stroke.w).arg(stroke.w * 0.97) }
    }
}
