import QtQuick
import QtQuick.Shapes
import "../../components/Geometry.js" as G

// WellShape — the plate behind one bar module (or one workspace tile): round, pill, cut corners or slanted, so the small
// shapes speak the same language as the bar they sit in. Plain rounded plates stay a Rectangle; a Shape loads only for cuts.
Item {
    id: root
    property color fill: "transparent"
    property color line: "transparent"
    property real lineWidth: 0
    property real radius: 0
    property real cut: 0
    property real cutAngle: 45
    property real skew: 0
    readonly property bool plain: cut <= 0 && skew === 0

    Rectangle {
        anchors.fill: parent
        visible: root.plain
        radius: Math.min(root.radius, height / 2, width / 2)
        color: root.fill
        border.width: root.lineWidth
        border.color: root.line
    }
    Loader {
        anchors.fill: parent
        active: !root.plain && root.width > 0 && root.height > 0
        sourceComponent: Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: root.fill
                strokeColor: root.lineWidth > 0 ? root.line : "transparent"
                strokeWidth: root.lineWidth > 0 ? root.lineWidth : -1
                joinStyle: ShapePath.MiterJoin
                PathSvg { path: G.path(root.width, root.height, { radius: root.skew !== 0 ? 0 : root.radius, chamfer: root.cut, chamferAngle: root.cutAngle, skewAngle: root.skew, inset: root.lineWidth / 2 }) }
            }
        }
    }
}
