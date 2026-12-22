import QtQuick
import qs.services
import "ReactorGeom.js" as G

// ReactorPeek — what is playing, in a small card beside the closed dial once the pointer rests on it: the title, then
// the artist and the time left. It never covers the dial, takes no input, and steps aside for the scrub knob, a flash
// pill or the bar.
Rectangle {
    id: peek
    required property var host
    required property var hit
    property bool suppressed: false
    readonly property bool want: peek.host.dialHover && !peek.host.want && peek.host.bar < 0.02 && !peek.hit.ringHot && !peek.host.scrubbing && !peek.suppressed
    property bool shown: false
    onWantChanged: if (peek.want) rest.restart(); else { rest.stop(); peek.shown = false }
    Timer { id: rest; interval: 350; onTriggered: peek.shown = true }
    readonly property real textW: Math.min(320, Math.max(title.implicitWidth, sub.implicitWidth, hintRoom.advanceWidth))

    // room for the longer hint, so the card keeps its width as the pointer moves over the dial
    TextMetrics { id: hintRoom; font: hint.font; text: qsTr("Click to pause. Click further out to open.") }

    width: peek.textW + 24
    height: col.implicitHeight + 16
    x: Math.round(peek.host.atLeft ? peek.host.cx - peek.host.r0 : peek.host.cx + peek.host.r0 - width)
    y: Math.round(peek.host.atTop ? peek.host.cy + peek.host.r0 * 1.12 + 6 : peek.host.cy - peek.host.r0 * 1.12 - 6 - height)
    radius: Theme.corner(8)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.96)
    border.width: 1
    border.color: Theme.hairline
    opacity: peek.shown ? 1 : 0
    visible: opacity > 0.01
    transform: Translate { y: (1 - peek.opacity) * (peek.host.atTop ? -6 : 6) }
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
    Accessible.ignored: true

    Column {
        id: col
        x: 12; y: 8
        spacing: 2
        Text {
            id: title
            width: peek.textW
            textFormat: Text.PlainText
            text: MprisService.title
            color: Theme.text
            font.family: Theme.fontDisplay
            font.pixelSize: ReactorState.textMain
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            id: sub
            width: peek.textW
            textFormat: Text.PlainText
            text: !MprisService.hasPlayer ? qsTr("Play a song and it shows up here")
                : [MprisService.artist, MprisService.live ? qsTr("Live") : qsTr("%1 left").arg(G.fmt(Math.max(0, peek.host.len - peek.host.pos)))].filter(s => s).join(" · ")
            color: Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: ReactorState.textSub
            font.features: Theme.fontFeatures
            elide: Text.ElideRight
        }
        Text {                                           // what the dial does, for anyone meeting it the first time
            id: hint
            width: peek.textW
            wrapMode: Text.WordWrap
            readonly property bool onHub: Math.hypot(peek.host.mouseX - peek.host.cx, peek.host.mouseY - peek.host.cy) < peek.host.r0 * (peek.host.dialStyle === "vinyl" ? 0.42 : 0.27)
            text: !hint.onHub || !MprisService.hasPlayer ? qsTr("Click to open. Scroll to skip 5 seconds.")
                : MprisService.playing ? qsTr("Click to pause. Click further out to open.") : qsTr("Click to play. Click further out to open.")
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeLg
        }
    }
}
