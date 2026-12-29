import QtQuick
import qs.services
import "InkMath.js" as IM

// LookGlass — the player's Glass look: the cover fills the window behind ribbed glass, and the song slides the glass off it.
// Loud parts bend the picture most. Drag the edge of the glass to move through the song, click the picture to play or
// pause. It is drawn again only when the edge has moved a pixel.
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
        property real held: hand.near || hand.holding ? 1 : 0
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
        property bool holding: false
        readonly property bool onPicture: look.host.shape.wide ? mouseX < look.host.shape.x - 24 : mouseY < look.host.shape.title
        readonly property bool near: containsMouse && look.host.canSeek && Math.abs(mouseX - pane.edge) < 40
        function at(x) { return IM.clamp((x + off) / Math.max(1, width), 0, 1) * look.host.player.length }
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: near || holding ? Qt.SizeHorCursor : onPicture ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.ignored: true                 // the arrow keys and Space do the same
        onPressed: m => { holding = near; off = pane.edge - m.x }
        onPositionChanged: m => { if (holding) look.host.scrub(at(m.x)) }
        onReleased: m => { if (!holding) { if (onPicture) look.host.player.togglePlay() } else if (look.host.scrubbing) look.host.seekTo(at(m.x)); holding = false }
        onCanceled: { holding = false; look.host.drop() }
        onWheel: w => look.host.volumeBy(w.angleDelta.y / 120 * 0.05)
    }
}
