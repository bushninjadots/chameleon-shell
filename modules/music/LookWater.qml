import QtQuick
import qs.services
import "InkMath.js" as IM

// LookWater — the player's Water look: the cover stands in a black sea at night and lights the water around it. Louder
// music makes rougher water, a touch sends rings, and a click on the cover plays or pauses. The water is drawn smaller than
// the window and stretched; the cover above it is drawn sharp.
Item {
    id: look
    required property var host
    readonly property var place: host.shape.water
    readonly property bool fast: false
    readonly property real unit: place.unit
    readonly property real most: InkLevel.light ? 0.5e6 : 0.95e6      // pixels of water
    readonly property real less: Math.min(host.ratio, Math.sqrt(most / Math.max(1, width * height)))
    property real time: 10
    property var rings: []
    function ringAt(i) { const r = rings[i]; return r ? Qt.vector4d(r[0], r[1], r[2], r[3]) : Qt.vector4d(0, 0, 0, 0) }
    function tick(dt) { look.time += dt }
    function touch(x, y, how) {
        const p = Theme.reducedMotion ? null : IM.onWater(x / unit - place.x, y / unit - place.y, place.side)
        if (!p) return
        look.rings = look.rings.concat([[p[0], p[1], look.time, how]]).slice(-4)
        look.host.stir(5)
    }

    ShaderEffect {
        anchors.fill: parent
        blending: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.round(width * look.less), Math.round(height * look.less))
        property var cover: look.host.art.texture
        readonly property real unit: look.unit
        readonly property real time: look.time
        readonly property real loud: look.host.loud
        readonly property real beat: look.host.beat
        readonly property real side: look.place.side
        readonly property real words: look.place.words
        readonly property vector2d box: Qt.vector2d(width, height)
        readonly property vector2d shift: Qt.vector2d(look.place.x, look.place.y)
        readonly property color light: look.host.accent
        readonly property color ground: look.host.ground
        readonly property vector4d ring0: look.ringAt(0)
        readonly property vector4d ring1: look.ringAt(1)
        readonly property vector4d ring2: look.ringAt(2)
        readonly property vector4d ring3: look.ringAt(3)
        fragmentShader: Qt.resolvedUrl("../../components/shaders/player-water.frag.qsb")
    }
    Item {
        id: cover
        x: (960 + look.place.side * 1500 / 9 - 312.5 + look.place.x) * look.unit
        y: (106.4 + look.place.y) * look.unit
        width: 625 * look.unit; height: 578 * look.unit
        clip: true
        ShaderEffect { width: 625 * look.unit; height: width; blending: false; property var source: look.host.art.texture }
    }
    MouseArea {
        id: hand
        property real last: 0
        property point at: Qt.point(-1, -1)
        anchors.fill: parent
        hoverEnabled: true
        readonly property bool onCover: mouseX > cover.x && mouseX < cover.x + cover.width && mouseY > cover.y && mouseY < cover.y + cover.width
        cursorShape: onCover ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.ignored: true                 // the play button and Space do the same
        onPressed: m => { if (onCover) look.host.player.togglePlay(); else look.touch(m.x, m.y, 1) }
        onPositionChanged: m => {
            const now = Date.now()
            if (now - last < 280 || Math.hypot(m.x - at.x, m.y - at.y) < 6) return
            last = now; at = Qt.point(m.x, m.y)
            look.touch(m.x, m.y, 0.45)
        }
        onWheel: w => look.host.volumeBy(w.angleDelta.y / 120 * 0.05)
    }
}
