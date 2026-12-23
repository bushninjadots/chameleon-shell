import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellBody — the ink in the well. Up to 16000 grains in one draw (shaders/inkwell-grains.vert) that make the cover, the
// pool, a sign or the time, and the real, sharp cover they settle into while nothing moves (shaders/inkwell-cover.frag).
// It only draws: InkwellInk moves the shape, and InkwellPlayer runs the clock.
Item {
    id: body
    required property var host                // centre, radius, media
    required property var ink                 // InkwellInk
    readonly property int maxGrains: 16000
    // small wells get finer grains, so the picture keeps its detail
    readonly property real grain: Math.max(1.55, Math.min(2.5, body.host.r / 62))
    readonly property bool light: Theme.base.hslLightness > 0.5

    // the cover, square; without one, ink in the theme's colours with a note in it
    Item {
        id: art
        width: 512; height: 512               // hidden by its texture: an Image inside an invisible item never uploads
        InkwellNoCover { anchors.fill: parent; visible: !body.ink.hasCover; note: MprisService.hasPlayer; onNoteChanged: artTex.scheduleUpdate() }
        Image {
            anchors.fill: parent
            visible: body.ink.hasCover
            source: body.ink.shownArt
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(512, 512)
            asynchronous: true
            smooth: true
            mipmap: true
            onStatusChanged: if (status === Image.Ready) artTex.scheduleUpdate()
        }
    }
    ShaderEffectSource {
        id: artTex
        width: 512; height: 512
        visible: false
        sourceItem: art
        hideSource: true
        live: false
        textureSize: Qt.size(512, 512)
        mipmap: true
        smooth: true
    }
    Connections {
        target: body.ink
        function onArtRevChanged() { artTex.scheduleUpdate() }
        function onSignRevChanged() { signTex.scheduleUpdate() }
    }
    Connections { target: Theme; function onPrismPrimaryChanged() { artTex.scheduleUpdate() } }

    InkwellSign { id: sign; width: 320; height: 320; name: body.ink.sign }
    ShaderEffectSource {
        id: signTex
        width: 320; height: 320
        visible: false
        sourceItem: sign
        hideSource: true
        live: false
        textureSize: Qt.size(320, 320)
        mipmap: true
        smooth: true
    }

    ShaderEffect {
        id: grains
        anchors.fill: parent
        visible: body.ink.settle < 0.999 || body.ink.ptrK > 0.003
        blending: true
        mesh: GridMesh { resolution: Qt.size(2 * body.maxGrains - 1, 1) }
        vertexShader: Qt.resolvedUrl("../../components/shaders/inkwell-grains.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
        Accessible.ignored: true
        readonly property var cover: artTex
        readonly property var glyph: signTex
        readonly property real count: Math.min(body.maxGrains, Math.PI * body.host.r * body.host.r / (body.grain * body.grain))
        readonly property real cols: 2 * body.maxGrains
        readonly property real rad: body.host.r
        readonly property vector2d centre: Qt.vector2d(body.host.cx, body.host.cy)
        readonly property vector2d mouth: Qt.vector2d(I.mix(1.5, I.footAt(body.host.slim) / I.GLASS, body.host.cut) * body.host.hand, I.FOOT.x / I.GLASS * body.host.cut * body.host.vs)   // along the neck, to the small dial
        readonly property vector4d shape: Qt.vector4d(body.ink.wCover, body.ink.wPool, body.ink.wWall, body.ink.wSwirl)
        readonly property vector2d cut: Qt.vector2d(body.host.cut * body.host.hand, body.host.cut * body.host.vs)
        readonly property var _at: I.signAt(body.ink.sign, body.host.hand, body.host.vs)
        readonly property vector2d signAt: Qt.vector2d(_at[0] * body.host.cut, _at[1] * body.host.cut)
        readonly property real glyphK: body.ink.signK
        readonly property real level: body.ink.level
        readonly property real wave: body.ink.wave
        readonly property real pour: body.ink.pour
        readonly property real side: body.ink.side
        readonly property real drain: body.ink.drain
        readonly property real front: body.ink.front
        readonly property real kick: body.ink.kick
        readonly property real sway: body.ink.sway
        readonly property real time: body.ink.time
        readonly property real spin: body.ink.spin
        readonly property real ptrK: body.ink.ptrK
        readonly property vector2d ptr: body.ink.ptr
        readonly property vector2d ptrV: body.ink.ptrV
        readonly property real themed: body.ink.themed ? 1 : 0
        readonly property real light: body.light ? 1 : 0
        readonly property real grain: body.grain
        readonly property color textCol: Theme.text
        readonly property color inkA: Theme.prismPrimary
        readonly property color floorCol: Theme.base
        readonly property color glyphCol: body.ink.signColor
    }
    ShaderEffect {
        visible: body.ink.settle > 0.001
        x: body.host.cx - body.host.r
        y: body.host.cy - body.host.r
        width: body.host.r * 2
        height: body.host.r * 2
        blending: true
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-cover.frag.qsb")
        Accessible.ignored: true
        readonly property var cover: artTex
        readonly property real rad: body.host.r
        readonly property real settle: body.ink.settle
        readonly property real cell: body.grain * 1.2
        readonly property real front: body.ink.front
        readonly property real kick: body.ink.kick
        readonly property real ptrK: body.ink.ptrK
        readonly property vector2d ptr: body.ink.ptr
        readonly property vector2d cut: Qt.vector2d(body.host.cut * body.host.hand, body.host.cut * body.host.vs)
    }
    // the small dial at the end of the neck: the same cover, whole
    ShaderEffect {
        visible: body.host.cut > 0.9 && settle > 0.001
        x: body.host.cx + I.footAt(body.host.slim) * body.host.hand * body.host.rc - rad
        y: body.host.cy + I.FOOT.x * body.host.vs * body.host.rc - rad
        width: rad * 2
        height: rad * 2
        blending: true
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-cover.frag.qsb")
        Accessible.ignored: true
        readonly property var cover: artTex
        readonly property real rad: body.host.rc * I.FOOT.glass
        readonly property real settle: Math.max(0, 1 - body.ink.pour * 1.4) * (1 - body.ink.drain)
        readonly property real cell: 2
        readonly property real front: body.ink.front
        readonly property real kick: body.ink.kick
        readonly property real ptrK: 0
        readonly property vector2d ptr: Qt.vector2d(9, 9)
        readonly property vector2d cut: Qt.vector2d(0, 0)
    }
}
