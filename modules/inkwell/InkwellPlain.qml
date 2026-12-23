import QtQuick
import QtQuick.Shapes
import qs.services
import "Inkwell.js" as I

// InkwellPlain — the dials without a graphics card (Qt's software renderer draws no shaders): the cover on the three
// quarters of the glass and in the small dial, the sign on a plain floor, and the time as an arc.
Item {
    id: plain
    required property var host
    readonly property real r: plain.host.r
    readonly property bool cut: plain.host.cut > 0.5
    readonly property bool cover: plain.host.ink.form === "cover" && !plain.host.ink.signOn
    readonly property real side: plain.r * 1.36
    x: plain.host.cx
    y: plain.host.cy
    Accessible.ignored: true
    component Art: Item {
        id: art
        InkwellNoCover { anchors.fill: parent; visible: !plain.host.ink.hasCover; note: MprisService.hasPlayer }
        Image {
            anchors.fill: parent
            visible: plain.host.ink.hasCover
            source: plain.host.ink.shownArt
            sourceSize: Qt.size(512, 512)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    Repeater {                                            // the whole half, then what is left of the other
        model: 2
        Item {
            id: half
            required property int index
            visible: plain.cover
            clip: true
            x: -plain.side / 2 + (half.index && plain.cut && plain.host.flip ? plain.side / 2 : 0)
            y: (half.index === 0) === (plain.host.vs > 0) ? -plain.side / 2 : 0
            width: half.index && plain.cut ? plain.side / 2 : plain.side
            height: plain.side / 2
            Art { x: -plain.side / 2 - half.x; y: -plain.side / 2 - half.y; width: plain.side; height: plain.side }
        }
    }
    Art {
        visible: plain.cut
        width: plain.host.rc * I.FOOT.glass * 1.36; height: width
        x: plain.host.rc * I.footAt(plain.host.slim) * plain.host.hand - width / 2
        y: plain.host.rc * I.FOOT.x * plain.host.vs - height / 2
    }
    InkwellSign {
        readonly property var at: I.signAt(name, plain.host.hand, plain.host.vs)
        width: plain.r * (plain.cut ? 1.44 : 1.8); height: width
        x: (plain.cut ? at[0] * plain.r : 0) - width / 2
        y: (plain.cut ? at[1] * plain.r : 0) - height / 2
        visible: !plain.cover
        name: plain.host.ink.signOn ? plain.host.ink.sign : ""
    }
    Shape {
        id: arc
        preferredRendererType: Shape.CurveRenderer
        readonly property real rr: plain.r * (plain.cut ? 1.1 : 1.2)
        readonly property real from: plain.cut ? I.ringFrom(plain.host.hand, plain.host.vs) * 180 / Math.PI : -90
        readonly property real span: plain.cut ? 270 : 360
        ShapePath {
            strokeWidth: 2; strokeColor: Theme.hairline; fillColor: "transparent"
            PathAngleArc { radiusX: arc.rr; radiusY: arc.rr; startAngle: arc.from; sweepAngle: arc.span }
        }
        ShapePath {
            strokeWidth: 5; strokeColor: Theme.prismPrimary; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { radiusX: arc.rr; radiusY: arc.rr; startAngle: arc.from; sweepAngle: Math.max(0.1, plain.host.media.prog * arc.span) }
        }
    }
}
