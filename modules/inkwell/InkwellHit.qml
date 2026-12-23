import QtQuick
import qs.services
import "Inkwell.js" as I
import "../PenWheel.js" as PenWheel

// InkwellHit — the well's input.
//   closed: click opens it. Right click plays or pauses.
//   open:   click plays or pauses; drag up or down for the volume; drag the ring to move through the song (let go to
//           play from there, right click or Esc puts it back).
//   both:   scroll for the volume, Shift and scroll to skip, middle click for favourite, mouse back / forward to skip.
Item {
    id: hit
    required property var host
    readonly property real radius: hit.host.rc
    x: hit.host.cx - hit.radius
    y: hit.host.cy - hit.radius
    width: hit.radius * 2
    height: hit.radius * 2

    function at(mx, my) { return Qt.vector2d((mx - hit.radius) / hit.host.r, (my - hit.radius) / hit.host.r) }
    function inRing(p) { const d = Math.hypot(p.x, p.y); return d > 1.05 && d < 1.47 }
    readonly property bool grabbing: area.mode !== ""
    readonly property bool ringHot: area.containsMouse && hit.host.open && hit.host.media.seekable && area.mode === "" && hit.inRing(hit.at(area.mouseX, area.mouseY))
    readonly property real hoverFrac: I.ringFraction(area.mouseX - hit.radius, area.mouseY - hit.radius)
    function cancel() {
        const was = area.mode
        area.mode = ""
        hit.host.media.scrubbing = false
        if (was === "seek") hit.host.ink.toRest()
        return was !== ""
    }

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: !hit.host.open ? qsTr("Open the music player") : MprisService.playing ? qsTr("Pause") : qsTr("Play")
    Accessible.description: MprisService.hasPlayer
        ? MprisService.title + (MprisService.artist ? qsTr(" by ") + MprisService.artist : "") + (hit.host.media.len > 0 ? ", " + I.fmt(hit.host.media.pos) + qsTr(" of ") + I.fmt(hit.host.media.len) : "")
        : qsTr("Nothing playing")
    Accessible.onPressAction: hit.press()
    function press() { hit.host.open ? hit.host.togglePlay() : hit.host.toggleOpen() }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
        cursorShape: area.mode === "seek" ? Qt.ClosedHandCursor : area.mode === "volume" ? Qt.SizeVerCursor : hit.ringHot ? Qt.OpenHandCursor : Qt.PointingHandCursor
        property string mode: ""                 // "" | press | volume | seek
        property real downY: 0
        property real downVol: 0
        onPressed: mouse => {
            const p = hit.at(mouse.x, mouse.y)
            if (Math.hypot(p.x, p.y) > 1.5) { mouse.accepted = false; return }
            if (area.mode !== "") { if (mouse.button !== Qt.LeftButton) hit.cancel(); return }
            switch (mouse.button) {
            case Qt.MiddleButton: hit.host.toggleLike(); return
            case Qt.BackButton: hit.host.skip(-1); return
            case Qt.ForwardButton: hit.host.skip(1); return
            case Qt.RightButton: hit.host.togglePlay(); return
            }
            if (!hit.host.open) { hit.host.toggleOpen(); return }
            hit.host.takeFocus()
            if (hit.inRing(p)) {
                if (!hit.host.media.seekable) { hit.host.cantSeek(); return }
                hit.host.media.scrubFrac = I.ringFraction(p.x, p.y)
                hit.host.media.scrubbing = true
                area.mode = "seek"
                hit.host.showScrub()
            } else { area.mode = "press"; area.downY = mouse.y; area.downVol = AudioService.muted ? 0 : AudioService.volume }
        }
        onPositionChanged: mouse => {
            const p = hit.at(mouse.x, mouse.y)
            if (area.mode === "seek") {
                hit.host.media.scrubFrac = I.scrubStep(hit.host.media.scrubFrac, I.ringFraction(p.x, p.y))
                hit.host.showScrub()
            } else if (area.mode !== "") {
                const dy = area.downY - mouse.y
                if (area.mode === "press" && Math.abs(dy) > 9) area.mode = "volume"
                if (area.mode === "volume") hit.host.setVolume(area.downVol + (dy - (dy < 0 ? -9 : 9)) / (hit.host.r * 1.7), true)
            } else hit.host.stir(p)
        }
        onReleased: mouse => {
            if (mouse.button !== Qt.LeftButton) return
            const m = area.mode
            area.mode = ""
            if (m === "seek") {
                hit.host.media.seekTo(hit.host.media.scrubFrac * hit.host.media.len)
                hit.host.media.scrubbing = false
                hit.host.ink.release(260)
            } else if (m === "volume") hit.host.ink.release(600)
            else if (m === "press") hit.host.togglePlay()
        }
        onCanceled: hit.cancel()
        onExited: hit.host.stir(null)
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
        function onTitleChanged() { if (area.mode === "seek") hit.cancel() }
        function onHasPlayerChanged() { hit.cancel() }
    }
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.signal
        visible: hit.activeFocus && hit.host.keyed
    }
}
