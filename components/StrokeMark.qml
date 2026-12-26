import QtQuick
import QtQuick.Shapes

// StrokeMark — a small drawing of thin strokes, given as an SVG path (ChameleonSelect's arrows and tick)
// In its own file: the live shell's hot reload refuses a new inline component.
Shape {
    property alias path: lines.path
    property alias weight: pen.strokeWidth
    property alias ink: pen.strokeColor
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        id: pen
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { id: lines }
    }
}
