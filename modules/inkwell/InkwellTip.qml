import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellTip — a line beside the player: the time under the pointer on the ring, or what plays when the closed well is pointed at.
Rectangle {
    id: tip
    required property var host
    required property var hit
    readonly property bool ring: tip.hit.ringHot
    readonly property bool song: tip.host.grow < 0.02 && !tip.host.open && tip.host.over && MprisService.hasPlayer
    readonly property real a: I.ringAngle(tip.hit.hoverFrac, tip.host.hand, tip.host.vs)
    readonly property real reachPx: tip.host.r * 0.78
    readonly property real body: tip.host.rc * I.below(tip.host.cut, tip.host.slim)
    readonly property real wantX: tip.ring ? tip.host.cx + Math.cos(tip.a) * tip.reachPx - tip.width / 2
        : tip.host.spot.middle ? tip.host.width / 2 - tip.width / 2 : tip.host.flip ? tip.host.cx - tip.body - 8 - tip.width : tip.host.cx + tip.body + 8
    x: Math.max(2, Math.min(tip.host.width - tip.width - 2, tip.wantX))
    y: tip.ring ? tip.host.cy + Math.sin(tip.a) * tip.reachPx - tip.height / 2
        : tip.host.spot.middle ? (tip.host.spot.top ? tip.host.cy + tip.host.rc + 6 : tip.host.cy - tip.host.rc - 6 - tip.height) : tip.host.cy - tip.height / 2
    width: Math.min(360, words.implicitWidth + 20)
    height: words.implicitHeight + 12
    radius: Theme.corner(8)
    color: Theme.elevated
    border.width: 1
    border.color: Theme.hairline
    visible: tip.opacity > 0.01
    opacity: tip.ring || tip.song ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
    Column {
        id: words
        x: 10; y: 6
        Text {
            width: Math.min(implicitWidth, 340)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: tip.ring ? I.fmt(tip.hit.hoverFrac * tip.host.media.len) : MprisService.title
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: InkwellState.textMain
            font.features: Theme.fontFeatures
        }
        Text {
            visible: !tip.ring && text !== ""
            width: Math.min(implicitWidth, 340)
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: MprisService.artist
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: InkwellState.textSub
        }
    }
}
