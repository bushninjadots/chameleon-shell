import QtQuick
import qs.services
import "InkMath.js" as IM

// LookGlass — the player's Glass look: the cover fills the window behind ribbed glass, and the song slides the glass off it.
// Loud parts bend the picture most. Drag the edge of the glass, or click anywhere, to move through the song. It is drawn
// again only when the edge has moved a pixel.
Item {
    id: look
    required property var host
    readonly property bool fast: false
    function tick(dt) { }

    ShaderEffect {
        id: pane
        anchors.fill: parent
        blending: false
        property var cover: look.host.art.texture
        property var song: look.host.loudness.texture
        readonly property real unit: look.host.shape.k
        readonly property real edge: Math.round((look.host.player.length > 0 ? look.host.progress : 0.5) * width * look.host.ratio) / look.host.ratio
        property real held: hand.near || hand.pressed ? 1 : 0
        Behavior on held { NumberAnimation { duration: Theme.animMs(200) } }
        readonly property vector2d box: Qt.vector2d(width, height)
        readonly property vector2d dim: Qt.vector2d(look.host.shape.dim[0], look.host.shape.dim[1])
        readonly property real down: look.host.shape.wide ? 0 : 1
        readonly property color light: look.host.accent
        readonly property color ground: look.host.ground
        fragmentShader: Qt.resolvedUrl("../../components/shaders/player-glass.frag.qsb")
    }
    MouseArea {
        id: hand
        property real off: 0                     // from the hand to the edge
        readonly property bool near: containsMouse && look.host.canSeek && Math.abs(mouseX - pane.edge) < 40
        function at(x) { return IM.clamp((x + off) / Math.max(1, width), 0, 1) * look.host.player.length }
        anchors.fill: parent
        hoverEnabled: true
        enabled: look.host.canSeek
        cursorShape: near || pressed ? Qt.SizeHorCursor : Qt.ArrowCursor
        Accessible.ignored: true                 // the arrow keys do the same
        onPressed: m => { off = Math.abs(pane.edge - m.x) < 40 ? pane.edge - m.x : 0; look.host.scrub(at(m.x)) }
        onPositionChanged: m => { if (pressed) look.host.scrub(at(m.x)) }
        onReleased: m => look.host.seekTo(at(m.x))
        onCanceled: look.host.drop()
        onWheel: w => look.host.volumeBy(w.angleDelta.y / 120 * 0.05)
    }
}
