import QtQuick
import qs.services
import "ReactorGeom.js" as G
import "../PenWheel.js" as PenWheel

// ReactorDialHit — the dial's input disc (also CornerReactor's elliptical mask item): press on the progress ring to
// scrub (drag round it), press elsewhere to pin / unpin the panel, wheel to seek ±5 s; Space/Enter pin from the keyboard.
// It sits under ReactorDial, so the play/pause hub above it takes its own clicks.
Item {
    id: hit
    required property var host
    readonly property real radius: hit.host.rr * 1.1
    x: hit.host.cx - hit.radius
    y: hit.host.cy - hit.radius
    width: hit.radius * 2
    height: hit.radius * 2

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: hit.host.want ? qsTr("Corner reactor: collapse music panel") : qsTr("Corner reactor: expand music panel")
    Accessible.onPressAction: hit.host.togglePin()
    Keys.onSpacePressed: hit.host.togglePin()
    Keys.onReturnPressed: hit.host.togglePin()

    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        property bool dragging: false
        function seekAt(mx, my) {
            if (!MprisService.canSeek || !(MprisService.length > 0)) return
            MprisService.seekTo(G.ringFraction(mx - hit.radius, my - hit.radius) * MprisService.length)
        }
        onPressed: mouse => {
            const d = Math.hypot(mouse.x - hit.radius, mouse.y - hit.radius)
            if (d > hit.radius) { mouse.accepted = false; return }
            if (Math.abs(d - hit.host.rr * 0.74) < 12 && MprisService.canSeek) { area.dragging = true; area.seekAt(mouse.x, mouse.y) }
            else hit.host.togglePin()
        }
        onPositionChanged: mouse => { if (area.dragging) area.seekAt(mouse.x, mouse.y) }
        onReleased: area.dragging = false
        onCanceled: area.dragging = false
        property real acc: 0
        onWheel: wheel => { const r = PenWheel.take(acc, wheel); acc = r.acc; if (r.steps) MprisService.seek(-5 * r.steps) }
    }

    Rectangle {                                          // keyboard focus ring
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Theme.signal
        visible: hit.activeFocus
    }
}
