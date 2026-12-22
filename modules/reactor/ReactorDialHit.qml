import QtQuick
import qs.services
import "ReactorGeom.js" as G
import "../PenWheel.js" as PenWheel

// ReactorDialHit — the dial's input disc (also CornerReactor's elliptical mask item). It sits under the dial faces, so
// the play/pause hub above it takes its own clicks.
//   ring (the progress ring, ±12 px): press and drag round it to scrub — the faces preview the target (host.scrubbing),
//     the seek is sent once on release, a drag past 12 o'clock holds at the end instead of wrapping, Esc / right-click
//     while dragging cancels; hovering the ring shows a ghost knob with its time (ReactorScrubCue).
//   elsewhere: click pins / unpins the bar; right-click opens the ⚙ customize page; middle-click plays / pauses;
//     the mouse back / forward buttons skip tracks.
//   wheel: ±5 s; Shift+wheel: previous / next track; Ctrl+wheel: volume ±5 %.
//   keys (focused): Space/Enter pin, ←/→ seek ±5 s, Shift+←/→ skip, ↑/↓ volume, K play / pause, media keys.
Item {
    id: hit
    required property var host
    readonly property real radius: hit.host.rr * 1.1
    readonly property real ringR: hit.host.rr * 0.74
    readonly property bool seekable: MprisService.canSeek && MprisService.length > 0
    // the pointer over the ring (the cue shows a ghost knob there) and the fraction it points at
    readonly property bool ringHot: area.containsMouse && hit.seekable && !area.dragging
        && G.onRing(Math.hypot(area.mouseX - hit.radius, area.mouseY - hit.radius), hit.ringR, 12)
    readonly property real hoverFrac: G.ringFraction(area.mouseX - hit.radius, area.mouseY - hit.radius)
    x: hit.host.cx - hit.radius
    y: hit.host.cy - hit.radius
    width: hit.radius * 2
    height: hit.radius * 2

    function seekBy(sec) {
        if (!hit.seekable) {                                       // a stream: relative seek, no length to show
            if (MprisService.canSeek) MprisService.seek(sec)
            else if (MprisService.hasPlayer) hit.host.flash(MprisService.live ? qsTr("Live: can't skip") : qsTr("Can't skip in this song"))
            return
        }
        const t = Math.max(0, Math.min(hit.host.len, hit.host.pos + sec))
        hit.host.seekTo(t)
        hit.host.flash((sec > 0 ? "+" : "−") + Math.abs(sec) + " s · " + G.fmt(t))
    }
    function skip(dir) {
        if (dir > 0 ? !MprisService.canNext : !MprisService.canPrevious) { hit.host.flash(dir > 0 ? qsTr("No next song") : qsTr("No previous song")); return }
        if (dir > 0) MprisService.next(); else MprisService.previous()
        hit.host.flash(dir > 0 ? qsTr("Next song") : qsTr("Previous song"))
    }
    function nudgeVolume(steps) {
        const v = Math.max(0, Math.min(1, AudioService.volume + 0.05 * steps))
        AudioService.setVolume(v)
        hit.host.flash(qsTr("Volume ") + Math.round(v * 100) + "%")
    }

    // opening the bar hands the dial the keyboard without drawing a focus ring; the ring shows once the keyboard is used
    property bool quiet: false
    function focusQuietly() { hit.quiet = true; hit.forceActiveFocus() }
    onActiveFocusChanged: if (!hit.activeFocus) hit.quiet = false
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: hit.host.want ? qsTr("Music dial: close the music bar") : qsTr("Music dial: open the music bar")
    Accessible.description: MprisService.hasPlayer
        ? MprisService.title + (MprisService.artist ? " — " + MprisService.artist : "")
          + (hit.seekable ? " · " + G.fmt(hit.host.pos) + " / " + G.fmt(hit.host.len) : "")
        : qsTr("Nothing playing")
    Accessible.onPressAction: hit.host.togglePin()
    Keys.onSpacePressed: hit.host.togglePin()
    Keys.onReturnPressed: hit.host.togglePin()
    Keys.onPressed: event => {
        const shift = event.modifiers & Qt.ShiftModifier
        if (event.key !== Qt.Key_Escape) hit.quiet = false
        switch (event.key) {
        case Qt.Key_Left: shift ? hit.skip(-1) : hit.seekBy(-5); break
        case Qt.Key_Right: shift ? hit.skip(1) : hit.seekBy(5); break
        case Qt.Key_Up: hit.nudgeVolume(1); break
        case Qt.Key_Down: hit.nudgeVolume(-1); break
        case Qt.Key_K: case Qt.Key_MediaTogglePlayPause: case Qt.Key_MediaPlay: case Qt.Key_MediaPause: MprisService.togglePlay(); break
        case Qt.Key_MediaNext: hit.skip(1); break
        case Qt.Key_MediaPrevious: hit.skip(-1); break
        case Qt.Key_Escape:
            if (!area.dragging) return
            area.cancel()
            break
        default: return
        }
        event.accepted = true
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
        cursorShape: area.dragging ? Qt.ClosedHandCursor : hit.ringHot ? Qt.OpenHandCursor : Qt.PointingHandCursor
        property bool dragging: false
        function fracAt(mx, my) { return G.ringFraction(mx - hit.radius, my - hit.radius) }
        function cancel() { area.dragging = false; hit.host.scrubbing = false }
        onPressed: mouse => {
            const d = Math.hypot(mouse.x - hit.radius, mouse.y - hit.radius)
            if (d > hit.radius) { mouse.accepted = false; return }
            if (area.dragging) {                                    // a second button during a scrub cancels it
                if (mouse.button !== Qt.LeftButton) area.cancel()
                return
            }
            if (mouse.button === Qt.MiddleButton) { MprisService.togglePlay(); return }
            if (mouse.button === Qt.BackButton) { hit.skip(-1); return }
            if (mouse.button === Qt.ForwardButton) { hit.skip(1); return }
            if (mouse.button === Qt.RightButton) {
                hit.host.shelfKind === "customize" ? hit.host.closeShelf() : hit.host.openShelf("customize")
                return
            }
            if (G.onRing(d, hit.ringR, 12) && hit.seekable) {
                area.dragging = true
                hit.host.scrubFrac = area.fracAt(mouse.x, mouse.y)
                hit.host.scrubbing = true
            } else hit.host.togglePin()
        }
        onPositionChanged: mouse => {
            if (area.dragging) hit.host.scrubFrac = G.scrubStep(hit.host.scrubFrac, area.fracAt(mouse.x, mouse.y))
        }
        onReleased: mouse => {
            if (!area.dragging || mouse.button !== Qt.LeftButton) return
            area.dragging = false
            if (hit.seekable) hit.host.seekTo(hit.host.scrubFrac * MprisService.length)
            hit.host.scrubbing = false
        }
        onCanceled: area.cancel()
        property real acc: 0
        onWheel: wheel => {
            const r = PenWheel.take(area.acc, wheel)
            area.acc = r.acc
            if (!r.steps) return
            if (wheel.modifiers & Qt.ControlModifier) hit.nudgeVolume(r.steps)
            else if (wheel.modifiers & Qt.ShiftModifier) hit.skip(r.steps > 0 ? -1 : 1)
            else hit.seekBy(-5 * r.steps)
        }
    }
    // Esc (ReactorContent) ends the scrub without seeking
    Connections { target: hit.host; function onScrubbingChanged() { if (!hit.host.scrubbing) area.dragging = false } }
    // a track change or a lost player mid-drag ends the scrub without seeking
    Connections {
        target: MprisService
        function onTitleChanged() { if (area.dragging) area.cancel() }
        function onHasPlayerChanged() { if (area.dragging) area.cancel() }
    }

    Rectangle {                                          // keyboard focus ring
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: 1
        border.color: Theme.signal
        visible: hit.activeFocus && !hit.quiet
    }
}
