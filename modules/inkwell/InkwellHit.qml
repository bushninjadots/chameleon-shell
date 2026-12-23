import QtQuick
import qs.services
import "Inkwell.js" as I
import "../PenWheel.js" as PenWheel

// InkwellHit — the input of a dial, the small one and the large one alike.
//   click: play or pause (the small one shows its line first). Right click plays or pauses, middle click is favourite,
//   mouse back and forward skip. Scroll for the volume, Shift and scroll to skip.
//   drag the ring to move through the song (let go to play from there, right click or Esc puts it back); drag up or down
//   on the large cover for the volume.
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
        cursorShape: area.mode === "seek" ? Qt.ClosedHandCursor : area.mode === "volume" ? Qt.SizeVerCursor : hit.ringHot ? Qt.OpenHandCursor : Qt.PointingHandCursor
        property string mode: ""                 // "" | press | ring | seek | volume
        property point down
        property real downVol: 0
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
            area.downVol = AudioService.muted ? 0 : AudioService.volume
            if (!hit.onRing(mouse.x - 4, mouse.y - 4)) area.mode = "press"
            else if (!hit.large) area.mode = hit.host.media.seekable ? "ring" : "press"     // small: only a drag seeks, a click still plays
            else if (hit.host.media.seekable) area.seek(mouse, true)
            else hit.host.cantSeek()
        }
        onPositionChanged: mouse => {
            const dy = area.down.y - mouse.y
            if (area.mode === "seek") area.seek(mouse, false)
            else if (area.mode === "ring" && Math.hypot(mouse.x - area.down.x, dy) > 6) area.seek(mouse, true)
            else if (area.mode === "press" && hit.large && Math.abs(dy) > 9) area.mode = "volume"
            if (area.mode === "volume") hit.host.setVolume(area.downVol + (dy - (dy < 0 ? -9 : 9)) / (hit.r * 1.7), true)
        }
        onReleased: mouse => {
            if (mouse.button !== Qt.LeftButton) return
            const m = area.mode
            area.mode = ""
            if (m === "seek") {
                hit.host.media.seekTo(hit.host.media.scrubFrac * hit.host.media.len)
                hit.host.media.scrubbing = false
                hit.host.unsay(260)
            } else if (m === "volume") hit.host.unsay(600)
            else if (m !== "") hit.large ? hit.host.togglePlay() : hit.host.tapped()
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
