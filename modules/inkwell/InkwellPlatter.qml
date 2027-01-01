import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellPlatter — the cover turns like a record: while a song plays, and by hand. A turn by hand moves through the song (I.TURN seconds each); let go, it plays from there. It stands still while a
// window lies over the closed player, while it shows the visualiser, during a change of song (InkwellTurn then sets it upright) and with reduced motion.
Item {
    id: platter
    required property var host
    visible: false
    property real angle: 0
    property real speed: 0                       // degrees a second
    property bool held: false
    readonly property real goal: MprisService.playing && !platter.host.buried && platter.host.face === platter.host.art ? I.SPIN : 0
    readonly property bool moving: !platter.held && !platter.host.turn.song && (platter.goal > 0 || platter.speed !== 0)
    property real _from: 0
    property real _turned: 0
    property real _hand: 0
    property double _at: 0
    property real _due: 0

    function grab() { platter.held = true; platter._from = platter.host.media.pos; platter._turned = 0; platter._hand = 0; platter._at = Date.now() }
    function turnBy(deg) {
        const now = Date.now(), m = platter.host.media
        platter._hand = I.mix(platter._hand, deg * 1000 / Math.max(4, now - platter._at), 0.4)
        platter._at = now
        if (platter.host.animate) platter.angle = (platter.angle + deg) % 360
        if (!m.seekable) return
        const to = I.turnedTo(platter._from, platter._turned + deg, m.len)
        platter._turned = (to - platter._from) * 360 / I.TURN          // no slack to take back at the song's ends
        m.scrubFrac = to / m.len
        m.scrubbing = true
        platter.host.say(I.fmt(to), "", 0, false)
    }
    function drop(fling) {
        if (!platter.held) return
        platter.held = false
        platter.speed = fling && platter.host.animate && Date.now() - platter._at < 90 ? I.clamp(platter._hand, -I.FLING, I.FLING) : 0
    }
    Connections {
        target: platter.host.turn
        function onEnded(kind) { if (kind === "song") { platter.angle = 0; platter.speed = 0 } }
    }
    Connections {
        target: platter.host
        function onAnimateChanged() { if (!platter.host.animate) { platter.angle = 0; platter.speed = 0 } }
    }
    // the small cover's edge moves a pixel in 1/30 s: more pictures than that only cost; large or fast it gets 60. At 30 a Timer
    // turns it: while a FrameAnimation runs, Qt draws every frame, also those in which it does nothing
    readonly property bool turning: platter.host.animate && platter.host.shown && platter.moving
    readonly property bool quick: platter.host.opening || Math.abs(platter.speed) > 90
    function turn(dt) {
        platter.speed = I.spinNext(platter.speed, platter.goal, dt)
        platter.angle = (platter.angle + platter.speed * dt) % 360
    }
    FrameAnimation {
        running: platter.turning && platter.quick
        onTriggered: {
            platter._due += Math.min(0.05, frameTime)
            if (platter._due < 0.0145) return
            platter.turn(platter._due)
            platter._due = 0
        }
    }
    Timer {
        property double last: 0
        interval: 33; repeat: true
        running: platter.turning && !platter.quick
        onRunningChanged: last = Date.now()
        onTriggered: { const now = Date.now(); platter.turn(Math.max(0, Math.min(0.1, (now - last) / 1000))); last = now }
    }
}
