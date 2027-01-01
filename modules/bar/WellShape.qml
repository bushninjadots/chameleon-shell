import QtQuick
import QtQuick.Shapes
import qs.services
import "../../components/Geometry.js" as G
import "../../services/theme/Contrast.js" as Contrast
import "Plates.js" as Plates

// WellShape — the plate behind one bar module (or one workspace tile). Without a button style it is round, pill, cut or slanted
// like the bar it sits in: plain rounded plates stay a Rectangle, a Shape loads only for cuts. With one (kind, Plates.js) it is
// that button: `heat` 0..1 is how lit it is (at rest, under the pointer, open), `lit` a button that is on (the current workspace).
Item {
    id: root
    property color fill: "transparent"
    property color line: "transparent"
    property real lineWidth: 0
    property real radius: 0
    property real cut: 0
    property real cutAngle: 45
    property real skew: 0
    property string kind: ""
    property bool first: true
    property bool last: true
    property bool standing: false
    property string cutCorner: ""        // a slanted plate cuts this corner of the button off, by cutBy px
    property real cutBy: 0
    property real heat: 0
    property bool lit: false
    property color ink: Theme.signal
    property string zone: "top"          // the part of the wallpaper it lies over (Theme.zoneLuma)
    readonly property bool styled: Plates.known(kind)
    readonly property bool sliced: cutBy > 0 && cutCorner !== ""
    readonly property bool ball: styled && !sliced && Plates.round(kind)       // truly round ends need no Shape
    readonly property bool told: lineWidth > 0                                 // the caller has a line to show: open, focused or a fault
    readonly property bool hollow: Plates.open(kind)
    readonly property real edge: told || hollow || kind === "glass" ? 1.25 : 0
    readonly property color body: lit ? ink : hollow ? tone(heat * 0.12)
        : kind === "glass" ? drop()
        : tone((kind === "disc" ? 0.17 : kind === "key" ? 0.14 : 0.12) + heat * 0.09)
    readonly property color rim: told ? line : lit ? ink
        : kind === "light" ? Qt.rgba(ink.r, ink.g, ink.b, 0.5 + heat * 0.4)
        : kind === "glass" ? tone(0.26 + heat * 0.2) : hollow ? tone(0.36 + heat * 0.3) : "transparent"
    function drop() { const c = Contrast.glassDrop(Theme.text, Theme.base, Theme.zoneInkLuma(zone), heat * 0.09); return Qt.rgba(c.r, c.g, c.b, c.a) }
    function tone(a) { return Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, a) }
    readonly property bool plain: !styled && !sliced && cut <= 0 && skew === 0

    Rectangle {
        anchors.fill: parent
        visible: root.plain || root.ball
        antialiasing: true
        radius: root.ball ? Math.min(width, height) / 2 : Math.min(root.radius, height / 2, width / 2)
        color: root.ball ? root.body : root.fill
        border.width: root.ball ? root.edge : root.lineWidth
        border.color: root.ball ? root.rim : root.line
    }
    Loader {
        anchors.fill: parent
        active: !root.plain && !root.styled && root.width > 0 && root.height > 0
        sourceComponent: Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: root.fill
                strokeColor: root.lineWidth > 0 ? root.line : "transparent"
                strokeWidth: root.lineWidth > 0 ? root.lineWidth : -1
                joinStyle: ShapePath.MiterJoin
                PathSvg { path: root.sliced && root.skew === 0 ? G.filleted(Plates.pts("", root.width, root.height, root.lineWidth / 2, { corner: root.cutCorner, cut: root.cutBy }))
                    : G.path(root.width, root.height, { radius: root.skew !== 0 ? 0 : root.radius, chamfer: root.cut, chamferAngle: root.cutAngle, skewAngle: root.skew, inset: root.lineWidth / 2 }) }
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: root.styled && !root.ball && root.width > 2 && root.height > 2
        sourceComponent: Shape {
            id: plate
            preferredRendererType: Shape.CurveRenderer
            readonly property real foot: root.kind === "key" ? Plates.FOOT : 0
            function outline(inset, h) {
                return G.filleted(Plates.pts(root.kind, root.width, h, inset, { first: root.first, last: root.last, corner: root.cutCorner, cut: root.cutBy, standing: root.standing }))
            }
            ShapePath {            // a key's foot
                fillColor: plate.foot > 0 ? (root.lit ? Qt.darker(root.ink, 1.7) : Qt.darker(Theme.base, 1.6)) : "transparent"
                strokeWidth: -1; strokeColor: "transparent"
                PathSvg { path: plate.foot > 0 ? plate.outline(0, root.height) : "" }
            }
            ShapePath {
                fillColor: root.body
                strokeWidth: root.edge > 0 ? root.edge : -1
                strokeColor: root.rim
                joinStyle: ShapePath.MiterJoin
                PathSvg { path: plate.outline(root.edge / 2, root.height - plate.foot) }
            }
        }
    }
}
