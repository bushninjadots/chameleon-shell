import QtQuick
import qs.services
import qs.components
import "InkMath.js" as IM

// SongLine — the whole song as thin bars, as loud as it is there, and where it plays now. Click or drag to move through it.
Item {
    id: line
    required property var host
    readonly property int bars: Math.max(8, Math.floor(width / 3))
    readonly property int head: Math.round(host.progress * bars)
    readonly property var levels: host.loudness.levels
    activeFocusOnTab: host.canSeek
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Position in the song, %1").arg(IM.fmt(host.pos))
    Accessible.onIncreaseAction: host.seekTo(host.pos + 5)
    Accessible.onDecreaseAction: host.seekTo(host.pos - 5)

    Repeater {
        model: line.bars
        Rectangle {
            required property int index
            readonly property real level: line.levels[Math.min(IM.PARTS - 1, Math.floor(index / line.bars * IM.PARTS))]
            x: index * 3
            y: line.height - height
            width: 1
            height: Math.max(1, Math.round((level < 0 ? 0.04 : level) * line.height * 0.5))
            color: index <= line.head ? line.host.accent : line.host.ink
            opacity: index <= line.head ? 0.95 : 0.24
        }
    }
    Rectangle { x: Math.round(line.host.progress * line.width); y: line.height * 0.22; width: 2; height: line.height - y; color: line.host.ink }
    FocusRing { shown: line.activeFocus; controlRadius: Theme.corner(4) }
    MouseArea {
        function at(x) { return IM.clamp(x / Math.max(1, width), 0, 1) * line.host.player.length }
        anchors.fill: parent
        enabled: line.host.canSeek
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        Accessible.ignored: true                 // the line itself says it
        onPressed: m => line.host.scrub(at(m.x))
        onPositionChanged: m => line.host.scrub(at(m.x))
        onReleased: m => line.host.seekTo(at(m.x))
        onCanceled: line.host.drop()
    }
}
