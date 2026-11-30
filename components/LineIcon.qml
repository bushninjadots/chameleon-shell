import QtQuick
import QtQuick.Shapes
import qs.services

// LineIcon — a 1.25px stroked icon on a 14×14 grid (GPU path), so icons never depend on font glyph coverage.
// Named shapes: "region" (corner brackets), "lens" (magnifier), "note" (music note), "bento" (2×2 tiles).
Shape {
    id: icon
    property string name: "region"
    property color color: Theme.text
    readonly property var paths: ({
        region: "M 0 4 L 0 0 L 4 0 M 10 0 L 14 0 L 14 4 M 14 10 L 14 14 L 10 14 M 4 14 L 0 14 L 0 10",
        lens: "M 6 1 C 9 1 11 3 11 6 C 11 9 9 11 6 11 C 3 11 1 9 1 6 C 1 3 3 1 6 1 Z M 9.5 9.5 L 14 14",
        bento: "M 0 0 L 6 0 L 6 6 L 0 6 Z M 8 0 L 14 0 L 14 6 L 8 6 Z M 0 8 L 6 8 L 6 14 L 0 14 Z M 8 8 L 14 8 L 14 14 L 8 14 Z",
        note: "M 5 12 C 5 13.5 3.5 14 2.5 14 C 1.5 14 0.5 13.5 0.5 12.5 C 0.5 11.5 1.5 11 2.5 11 C 3.5 11 5 11.5 5 12 Z M 5 12 L 5 1 L 13 0 L 13 3 L 5 4"
    })
    implicitWidth: 14
    implicitHeight: 14
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true
    ShapePath {
        strokeColor: icon.color
        strokeWidth: 1.25
        fillColor: "transparent"
        capStyle: ShapePath.SquareCap
        joinStyle: ShapePath.MiterJoin
        scale: Qt.size(icon.width / 14, icon.height / 14)
        PathSvg { path: icon.paths[icon.name] || "" }
    }
}
