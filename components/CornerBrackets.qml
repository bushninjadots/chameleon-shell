import QtQuick
import QtQuick.Shapes
import qs.services

// CornerBrackets — crisp 4-corner L-brackets with optional 45-degree chamfer, hairlines, and coordinate readout.
// Compact defaults: bracketSize 16, strokeWidth 1.5, chamfer 4. Set chamfer: 0 for sharp 90-degree clamps.
Item {
    id: root

    property real bracketSize: 16
    property real strokeWidth: 1.5
    property real chamfer: 4                   // 0 = sharp 90° L-bracket; >0 = 45° chamfered corner
    property color color: Theme.signal
    property string coordText: ""              // e.g. "XP -19 / Y -847"
    property string coordAlign: "right"        // "right" | "left"
    property color coordColor: Theme.muted
    property bool showHairlines: false
    property color hairlineColor: Theme.hairline

    implicitWidth: 200
    implicitHeight: 90

    readonly property real s: Math.max(4, Math.min(bracketSize, width / 2, height / 2))
    readonly property real c: Math.max(0, Math.min(chamfer, s * 0.45))

    Rectangle {
        visible: root.showHairlines
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: root.hairlineColor
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: root.strokeWidth
            capStyle: ShapePath.SquareCap
            joinStyle: ShapePath.MiterJoin

            PathSvg {
                path: {
                    const w = Math.round(root.width)
                    const h = Math.round(root.height)
                    const s = Math.round(root.s)
                    const c = Math.round(root.c)
                    const o = root.strokeWidth / 2
                    if (w <= 0 || h <= 0) return ""

                    if (c >= 1) {
                        return [
                            "M" + o + "," + s + "L" + o + "," + (o + c) + "L" + (o + c) + "," + o + "L" + s + "," + o,
                            "M" + (w - s) + "," + o + "L" + (w - o - c) + "," + o + "L" + (w - o) + "," + (o + c) + "L" + (w - o) + "," + s,
                            "M" + o + "," + (h - s) + "L" + o + "," + (h - o - c) + "L" + (o + c) + "," + (h - o) + "L" + s + "," + (h - o),
                            "M" + (w - o) + "," + (h - s) + "L" + (w - o) + "," + (h - o - c) + "L" + (w - o - c) + "," + (h - o) + "L" + (w - s) + "," + (h - o)
                        ].join(" ")
                    }

                    return [
                        "M" + o + "," + s + "L" + o + "," + o + "L" + s + "," + o,
                        "M" + (w - s) + "," + o + "L" + (w - o) + "," + o + "L" + (w - o) + "," + s,
                        "M" + o + "," + (h - s) + "L" + o + "," + (h - o) + "L" + s + "," + (h - o),
                        "M" + (w - o) + "," + (h - s) + "L" + (w - o) + "," + (h - o) + "L" + (w - s) + "," + (h - o)
                    ].join(" ")
                }
            }
        }
    }

    Text {
        visible: root.coordText.length > 0
        text: root.coordText
        color: root.coordColor
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
        font.features: Theme.fontFeatures
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 3
        anchors.right: root.coordAlign === "left" ? undefined : parent.right
        anchors.rightMargin: root.coordAlign === "left" ? 0 : Math.min(root.s + 4, root.width * 0.25)
        anchors.left: root.coordAlign === "left" ? parent.left : undefined
        anchors.leftMargin: root.coordAlign === "left" ? Math.min(root.s + 4, root.width * 0.25) : 0
    }
}
