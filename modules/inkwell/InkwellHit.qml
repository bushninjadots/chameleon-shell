import QtQuick
import qs.services
import "Inkwell.js" as I
import "../PenWheel.js" as PenWheel

// InkwellHit — the input of a dial, the small one and the large one alike.
//   click: play or pause (the small one shows its line first). Right click plays or pauses, middle click is favourite,
//   mouse back and forward skip. Scroll for the volume, Shift and scroll to skip.
//   drag the ring, or turn the cover like a record, to move through the song (let go to play from there, right click or
//   Esc puts it back). The pointer stirs the cover's ink (InkwellStir).
Item {
    id: hit
    required property var host
    property bool large: false
    readonly property real r: width / 2
    height: width

    readonly property bool grabbing: area.mode !== ""
    readonly property bool ringHot: area.containsMouse && hit.host.media.seekable && area.mode === "" && hit.onRing(area.mouseX, area.mouseY)
    readonly property real hoverFrac: I.ringFraction(area.mouseX - hit.r, area.mouseY - hit.r)
    function onRing(x, y) { const d = Math.hypot(x - hit.r, y - hit.r); return d > hit.r - (hit.large ? 12 : 9) && d < hit.r + 6 }
    function cancel() {
        const was = area.mode
        area.mode = ""
        hit.host.media.scrubbing = false
        hit.host.platter.drop(false)
        if (was) hit.host.say("", "", 0, false)
        return was !== ""
    }

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: !MprisService.hasPlayer ? qsTr("Open the music player") : MprisService.playing ? qsTr("Pause") : qsTr("Play")
    Accessible.description: MprisService.hasPlayer
        ? MprisService.title + (MprisService.artist ? qsTr(" by ") + MprisService.artist : "") + (hit.host.media.len > 0 ? ", " + I.fmt(hit.host.media.pos) + qsTr(" of ") + I.fmt(hit.host.media.len) : "")
        : qsTr("Nothing playing")
    Accessible.onPressAction: hit.host.togglePlay()

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
        cursorShape: area.mode === "seek" || area.mode === "turn" ? Qt.ClosedHandCursor : hit.ringHot ? Qt.OpenHandCursor : Qt.PointingHandCursor
        property string mode: ""                 // "" | press | ring | seek | turn
        property point down
        property point last                      // where the pointer was, from the middle
        property bool near: false                // `last` is a moment old
        onExited: { area.near = false; hit.host.stir.leave() }
        function frac(m) { return I.ringFraction(m.x - 4 - hit.r, m.y - 4 - hit.r) }
        function seek(m, start) {
            const f = area.frac(m)
            hit.host.media.scrubFrac = start ? f : I.scrubStep(hit.host.media.scrubFrac, f)
            hit.host.media.scrubbing = true
            area.mode = "seek"
            hit.host.say(I.fmt(hit.host.media.scrubFrac * hit.host.media.len), "", 0, false)
        }
        onPressed: mouse => {
            if (Math.hypot(mouse.x - 4 - hit.r, mouse.y - 4 - hit.r) > hit.r + 6) { mouse.accepted = false; return }
            if (area.mode !== "") { if (mouse.button !== Qt.LeftButton) hit.cancel(); return }
            switch (mouse.button) {
            case Qt.MiddleButton: hit.host.toggleLike(); return
            case Qt.BackButton: hit.host.skip(-1); return
            case Qt.ForwardButton: hit.host.skip(1); return
            case Qt.RightButton: hit.host.togglePlay(); return
            }
            if (hit.large) hit.host.takeFocus()
            area.down = Qt.point(mouse.x, mouse.y)
            if (!hit.onRing(mouse.x - 4, mouse.y - 4)) area.mode = "press"
            else if (!hit.large) area.mode = hit.host.media.seekable ? "ring" : "press"     // small: only a drag seeks, a click still plays
            else if (hit.host.media.seekable) area.seek(mouse, true)
            else hit.host.cantSeek()
        }
        onPositionChanged: mouse => {
            const far = Math.hypot(mouse.x - area.down.x, mouse.y - area.down.y), at = Qt.point(mouse.x - 4 - hit.r, mouse.y - 4 - hit.r)
            const deg = area.near && Math.hypot(at.x, at.y) > hit.r * 0.12 ? I.swept(area.last.x, area.last.y, at.x, at.y) : 0       // the very middle turns nothing
            area.last = at; area.near = true
            const cover = hit.host.coverRadius(hit.large)
            hit.host.stir.touch(at.x / cover, at.y / cover)
            if (area.mode === "turn") hit.host.platter.turnBy(deg)
            else if (area.mode === "seek") area.seek(mouse, false)
            else if (area.mode === "ring" && far > 6) area.seek(mouse, true)
            else if (area.mode === "press" && far > 6 && MprisService.hasPlayer) { area.mode = "turn"; hit.host.platter.grab() }
        }
        onReleased: mouse => {
            if (mouse.button !== Qt.LeftButton) return
            const m = area.mode
            area.mode = ""
            if (m === "seek" || m === "turn") {
                hit.host.platter.drop(true)
                if (hit.host.media.scrubbing) hit.host.media.seekTo(hit.host.media.scrubFrac * hit.host.media.len)
                hit.host.media.scrubbing = false
                hit.host.unsay(260)
            } else if (m !== "") hit.large ? hit.host.togglePlay() : hit.host.tapped()
        }
        onCanceled: hit.cancel()
        property real acc: 0
        onWheel: wheel => {
            const r = PenWheel.take(area.acc, wheel)
            area.acc = r.acc
            if (!r.steps) return
            if (wheel.modifiers & Qt.ShiftModifier) hit.host.skip(r.steps > 0 ? -1 : 1)
            else hit.host.setVolume((AudioService.muted ? 0 : AudioService.volume) + 0.05 * r.steps, false)
        }
    }
    // a song that changes or a player that goes away mid-drag ends the drag without a seek
    Connections {
        target: MprisService
        function onTitleChanged() { if (hit.host.media.scrubbing) hit.cancel() }
        function onHasPlayerChanged() { hit.cancel() }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.signal
        visible: hit.activeFocus && hit.host.keyed
    }
}
