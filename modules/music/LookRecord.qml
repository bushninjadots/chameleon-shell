import QtQuick
import qs.services
import "InkMath.js" as IM

// LookRecord — the player's Record look: a record under a lamp whose grooves are the song, and an arm whose needle moves
// inwards with it. Drag the record to turn it, click a groove to go there, click the label to play or pause.
Item {
    id: look
    required property var host
    readonly property var place: host.shape.record
    readonly property bool fast: hand.pressed    // every frame while it is under the hand
    readonly property real needle: IM.needle(host.progress)
    property real turn: 0
    property real spin: host.playing ? 1 : 0
    function tick(dt) {
        look.spin += ((host.playing && !hand.pressed ? 1 : 0) - look.spin) * Math.min(1, dt * 2.5)
        if (!hand.pressed) look.turn = (look.turn + look.spin * dt * 1.05) % (Math.PI * 2)
    }

    ShaderEffect {
        anchors.fill: parent
        blending: false
        property var cover: look.host.art.texture
        property var song: look.host.loudness.texture
        readonly property real unit: look.place.unit
        readonly property real turn: look.turn
        readonly property real needle: look.needle
        readonly property real level: look.host.beat
        readonly property real slope: look.host.shape.wide ? 1 : 0
        readonly property vector2d box: Qt.vector2d(width, height)
        readonly property vector2d middle: Qt.vector2d(look.place.x, look.place.y)
        readonly property color light: look.host.accent
        readonly property color ground: look.host.ground
        fragmentShader: Qt.resolvedUrl("../../components/shaders/player-record.frag.qsb")
    }
    RecordArm {
        x: look.place.x * look.place.unit; y: look.place.y * look.place.unit
        scale: look.place.unit
        transformOrigin: Item.TopLeft
        at: IM.arm(look.needle)
        tip: look.host.accent
    }

    MouseArea {
        id: hand
        property real lastX: 0
        property real lastY: 0
        property bool turning: false             // it moved far enough to be no click
        property point from: Qt.point(0, 0)
        property real to: 0
        readonly property real cx: look.place.x * look.place.unit
        readonly property real cy: look.place.y * look.place.unit
        function away(x, y) { return Math.hypot(x - cx, y - cy) / look.place.unit }
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: pressed ? Qt.ClosedHandCursor : away(mouseX, mouseY) > IM.RIM ? Qt.ArrowCursor : away(mouseX, mouseY) <= IM.LABEL ? Qt.PointingHandCursor : Qt.OpenHandCursor
        Accessible.ignored: true                 // the buttons, the line and the keys do the same
        onPressed: m => {
            m.accepted = away(m.x, m.y) <= IM.RIM
            lastX = m.x; lastY = m.y; from = Qt.point(m.x, m.y); turning = false; to = look.host.pos
        }
        onPositionChanged: m => {
            if (!pressed) return
            if (!turning && Math.hypot(m.x - from.x, m.y - from.y) < 6) return
            turning = true
            const d = away(m.x, m.y) < 30 ? 0 : IM.angleDelta(cx, cy, lastX, lastY, m.x, m.y)      // over the middle it has no direction
            lastX = m.x; lastY = m.y
            look.turn += d
            if (look.host.canSeek) { to = IM.clamp(to + d / (Math.PI * 2) * IM.TURN, 0, look.host.player.length); look.host.scrub(to) }
        }
        onReleased: m => {
            const r = away(m.x, m.y)
            if (turning) { if (look.host.canSeek) look.host.seekTo(to) }
            else if (r <= IM.LABEL) look.host.player.togglePlay()
            else if (r >= IM.LAST - 20) look.host.seekTo(IM.groove(r) * look.host.player.length)
            look.host.stir(2)
        }
        onCanceled: look.host.drop()
        onWheel: w => look.host.volumeBy(w.angleDelta.y / 120 * 0.05)
    }
}
