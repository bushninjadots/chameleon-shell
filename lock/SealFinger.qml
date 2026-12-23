// SealFinger — a fingertip for the reader: five arches and a core, cut to an oval.
import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property color color: "white"
    readonly property real u: height / 188          // drawn 152 × 188, core at the middle
    Shape {
        width: 152; height: 188
        transformOrigin: Item.TopLeft; scale: root.u
        preferredRendererType: Shape.CurveRenderer
        component Ridge: ShapePath {
            property real r: 0
            property real left: 0
            property real right: 0
            strokeColor: root.color; strokeWidth: 8.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            startX: 76 - r; startY: 94 + left
            PathLine { x: 76 - r; y: 82 }
            PathArc { x: 76 + r; y: 82; radiusX: r; radiusY: r }
            PathLine { x: 76 + r; y: 94 + right }
        }
        ShapePath { strokeColor: root.color; strokeWidth: 8.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; startX: 76; startY: 90; PathLine { x: 76; y: 140 } }
        Ridge { r: 15; left: 58; right: 32 }
        Ridge { r: 30; left: 38; right: 74 }
        Ridge { r: 45; left: 66; right: 50 }
        Ridge { r: 60; left: 42; right: 40 }
    }
}
