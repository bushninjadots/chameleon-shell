pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "ReactorGeom.js" as G

// ReactorSeek — the bar's seek control: a dot waveform (70 bars, a stable silhouette per track) with the played part
// in the progress ink and a playhead. Bars within about 4 of the pointer swell up to 1.7x; played bars pulse a
// little with the spectrum. Click or drag to seek; Left / Right seek 5 s from the keyboard.
Item {
    id: seek
    required property var host
    readonly property int count: 70
    readonly property var heights: G.waveHeights(seek.count, MprisService.title + MprisService.artist)
    readonly property real hoverF: hov.hovered ? Math.max(0, Math.min(1, hov.point.position.x / Math.max(1, seek.width))) : -1
    implicitHeight: 22

    activeFocusOnTab: MprisService.canSeek
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Track position")
    Keys.onLeftPressed: MprisService.seek(-5)
    Keys.onRightPressed: MprisService.seek(5)

    Repeater {
        model: seek.count
        Rectangle {
            required property int index
            readonly property real f: index / seek.count
            readonly property bool played: f < seek.host.prog
            readonly property real swell: seek.hoverF >= 0 ? 1 + 0.7 * Math.exp(-Math.pow((f - seek.hoverF) * seek.count / 4, 2)) : 1
            readonly property real live: played && MprisService.playing ? 1 + 0.25 * (Number(seek.host.spec[index % 32]) || 0) : 1
            x: index * seek.width / seek.count
            width: 2
            height: Math.min(seek.height, Math.max(2, seek.heights[index] * seek.height * swell * live))
            y: (seek.height - height) / 2
            color: played ? seek.host.progInk
                : seek.hoverF >= 0 && f < seek.hoverF ? Qt.rgba(seek.host.accent.r, seek.host.accent.g, seek.host.accent.b, 0.35)
                : Theme.hairline
        }
    }
    Rectangle {                                          // playhead
        x: seek.width * seek.host.prog - 1
        width: 3
        height: seek.height
        color: seek.activeFocus ? Theme.signal : Theme.text
    }
    HoverHandler { id: hov; cursorShape: MprisService.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor }
    MouseArea {
        anchors.fill: parent
        enabled: MprisService.canSeek
        preventStealing: true
        function seekAt(mx) { MprisService.seekTo(Math.max(0, Math.min(1, mx / width)) * MprisService.length) }
        onPressed: mouse => seekAt(mouse.x)
        onPositionChanged: mouse => { if (pressed) seekAt(mouse.x) }
    }
}
