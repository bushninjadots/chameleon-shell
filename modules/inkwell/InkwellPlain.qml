import QtQuick
import QtQuick.Shapes
import qs.services

// InkwellPlain — the well without a graphics card (Qt's software renderer draws no shaders): the cover in the circle, the
// sign on a plain floor, and the time as an arc.
Item {
    id: plain
    required property var host
    readonly property real r: plain.host.r
    readonly property bool cover: plain.host.ink.form === "cover" && !plain.host.ink.signOn
    x: plain.host.cx - plain.r * 1.3
    y: plain.host.cy - plain.r * 1.3
    width: plain.r * 2.6
    height: plain.r * 2.6
    Accessible.ignored: true
    Item {
        anchors.centerIn: parent
        width: plain.r * 1.36
        height: width
        visible: plain.cover
        InkwellNoCover { anchors.fill: parent; visible: !plain.host.ink.hasCover }
        Image {
            anchors.fill: parent
            visible: plain.host.ink.hasCover
            source: plain.host.ink.shownArt
            sourceSize: Qt.size(512, 512)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    InkwellSign { anchors.centerIn: parent; width: plain.r * 1.8; height: width; visible: !plain.cover; name: plain.host.ink.signOn ? plain.host.ink.sign : "" }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 2; strokeColor: Theme.hairline; fillColor: "transparent"
            PathAngleArc { centerX: plain.width / 2; centerY: plain.height / 2; radiusX: plain.r * 1.2; radiusY: plain.r * 1.2; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeWidth: 5; strokeColor: Theme.prismPrimary; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: plain.width / 2; centerY: plain.height / 2; radiusX: plain.r * 1.2; radiusY: plain.r * 1.2; startAngle: -90; sweepAngle: Math.max(0.1, plain.host.media.prog * 360) }
        }
    }
}
