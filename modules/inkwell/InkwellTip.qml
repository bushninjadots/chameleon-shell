import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellTip — the time under the pointer while it is on a cover's ring.
Rectangle {
    id: tip
    required property var host
    required property var hit
    property real cx: 0                          // the cover's middle
    property real cy: 0
    readonly property real a: (tip.hit.hoverFrac - 0.25) * Math.PI * 2
    readonly property real reachPx: tip.hit.large ? tip.hit.r * 0.72 : 0
    x: tip.cx + Math.cos(tip.a) * tip.reachPx - width / 2
    y: tip.cy + Math.sin(tip.a) * tip.reachPx - height / 2
    width: words.implicitWidth + 16
    height: words.implicitHeight + 8
    radius: Theme.corner(8)
    color: Theme.elevated
    border.width: 1
    border.color: Theme.hairline
    visible: opacity > 0.01
    opacity: tip.hit.ringHot && !tip.host.turn.busy ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
    Text {
        id: words
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: I.fmt(tip.hit.hoverFrac * tip.host.media.len)
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: InkwellState.textMain
        font.features: Theme.fontFeatures
    }
}
