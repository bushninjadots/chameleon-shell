import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "Inkwell.js" as I

// InkwellDial — a round cover with a thin ring for the time: the small one at rest and the large one beside the list.
// Paused it dims under a play sign; a note (the volume, a time, a choice made with a key) shows on it for a moment.
Item {
    id: dial
    required property var host
    property real r: 50
    readonly property real inner: dial.r - Math.min(7, dial.r * 0.2)
    readonly property bool fault: !MprisService.hasPlayer && InkwellState.lostName !== ""
    readonly property bool noted: dial.host.note !== "" || dial.host.noteIcon !== ""
    readonly property string sign: dial.noted ? dial.host.noteIcon : MprisService.hasPlayer && !MprisService.playing && !dial.host.late ? "play" : ""
    readonly property string says: dial.host.note !== "" ? dial.host.note : dial.fault && !dial.noted ? "[!]" : ""
    readonly property bool dim: dial.noted || dial.fault || dial.sign !== ""
    width: dial.r * 2; height: width

    Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72) }
    InkwellCover {
        anchors.centerIn: parent
        width: dial.inner * 2; height: width
        art: dial.host.face
        rotation: dial.host.platter.angle
        opacity: 1 - 0.85 * InkwellState.drain       // the sleep timer's last seconds
        visible: !dial.host.turn.song && !stirred.visible                // the grains show it then
    }
    InkwellGrains {
        id: stirred
        anchors.centerIn: parent
        width: dial.inner * 2; height: width
        art: dial.host.face
        stir: dial.host.stir
        rotation: dial.host.platter.angle
        opacity: 1 - 0.85 * InkwellState.drain
        visible: dial.host.stir.busy && !dial.host.turn.song
    }
    Rectangle {
        anchors.centerIn: parent
        width: dial.inner * 2; height: width; radius: width / 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.62)
        opacity: dial.dim ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(150) } }
        LineIcon {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: dial.sign === "play" ? dial.r * 0.02 : 0
            visible: dial.sign !== ""
            width: Math.round(dial.r * 0.5); height: width
            name: dial.sign
            color: dial.noted && dial.host.noteOn ? Theme.nominal : Theme.text
            fill: dial.noted && dial.host.noteOn && dial.sign === "heart" ? color : "transparent"
        }
        Text {
            anchors.centerIn: parent
            visible: text !== ""
            textFormat: Text.PlainText
            text: dial.says
            color: dial.fault && !dial.noted ? Theme.warning : Theme.text
            font.family: Theme.font
            font.pixelSize: dial.r > 80 ? InkwellState.textTitle : InkwellState.textMain
            font.features: Theme.fontFeatures
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: dial.r * 2 - 5; height: width; radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.2)
    }
    Shape {
        id: arc
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real rr: dial.r - 3
        readonly property bool waits: dial.host.late
        visible: arc.waits || dial.host.ringFrac > 0.001
        ShapePath {
            strokeWidth: dial.host.media.scrubbing ? 3 : 1.8
            strokeColor: Theme.text; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: dial.r; centerY: dial.r; radiusX: arc.rr; radiusY: arc.rr
                startAngle: -90 + (arc.waits ? dial.host.spin : 0); sweepAngle: arc.waits ? 70 : Math.max(0.5, Math.min(359.9, dial.host.ringFrac * 360)) }
        }
    }
}
