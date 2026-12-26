pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../lock/Sleeper.js" as Tone
import "Cybergirl.js" as G

// CybergirlFigure — a drift of ash that gathers into a girl who smokes a cigarette, blows the smoke at the screen, and comes apart
// where the pointer touches her. The state is Cybergirl.js, her movement and the smoke are in components/shaders/cybergirl*.
Item {
    id: root
    property string file: ""
    property bool still: false            // reduced motion: she is simply there, without smoke
    property bool stay: false             // she never sinks back into ash
    property bool light: false            // a light wallpaper needs darker smoke
    property real share: 1                // of the grains: 0.5 with light ink
    property var tones: []                // the wallpaper's colours [body, dim parts, glints]; empty: her own
    property vector4d hole                // x, y, r: a round thing in front of her, kept clear of grains
    function tone(i) { const t = Tone.tone(tones.length === 3 ? Qt.color(tones[i]) : null); return Qt.vector4d(t[0], t[1], t[2], t[3]) }
    readonly property vector4d skin: tone(0)
    readonly property vector4d shade: tone(1)
    readonly property vector4d glint: tone(2)
    readonly property vector4d haze: light ? Qt.vector4d(0.50, 0.55, 0.61, 0.60) : Qt.vector4d(0.74, 0.86, 0.90, 0.74)
    readonly property real size: G.scale(width, height)
    readonly property real centreX: width > height * 1.2 ? width * 0.62 : width / 2
    readonly property bool ready: picture.status === Image.Ready && GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.Unknown
    readonly property bool moving: _moving && ready
    readonly property alias form: pose.form
    property bool _moving: false
    property bool _torn: false
    property real _due: 0
    property var _last: null
    readonly property var _s: G.make(Math.random() * 20)
    readonly property var _parts: G.meshes(G.share(size, share))
    QtObject { id: pose; property real time; property real cyc; property real since; property real form; property real gone; property real shown }

    readonly property rect zone: Qt.rect(centreX - G.AROUND * size, height - G.ABOVE * size, 2 * G.AROUND * size, G.ABOVE * size)     // her, to the end of the cigarette
    function near(x, y) { return _s.form > 0.15 && x > zone.x && x < zone.x + zone.width && y > zone.y }
    function disturb() { if (!still) { G.wake(_s); _moving = true } }
    function touch(x, y) {
        const l = _last
        _last = Qt.point(x, y)
        if (!l || still || _s.form <= 0.05) return
        G.touch(_s, l.x, l.y, x, y, width, height, size, near(x, y))
    }
    function away() { _last = null }
    function tick(dt) {
        _moving = G.step(_s, dt, stay, still)
        pose.time = _s.time; pose.cyc = _s.cyc; pose.since = _s.since; pose.form = _s.form; pose.gone = _s.gone; pose.shown = G.shown(_s)
        if (_s.torn > 0 || _torn) field.requestPaint()
        _torn = _s.torn > 0
    }
    onStillChanged: tick(0)
    onStayChanged: tick(0)
    Component.onCompleted: tick(0)
    FrameAnimation {
        running: root.moving && root.visible
        onTriggered: { root._due += Math.min(0.05, frameTime); if (root._due >= G.FRAME * 0.6) { const dt = root._due; root._due = 0; root.tick(dt) } }
    }

    Image { id: picture; visible: false; asynchronous: true; smooth: false; mipmap: false; source: root.file ? "file://" + root.file : "" }
    // what the pointer did to the grains around each spot, as a small picture (Cybergirl.js: cell)
    Canvas {
        id: field
        width: G.COLS; height: G.ROWS
        renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        onPaint: {                        // cell by cell: putImageData draws nothing here
            const c = getContext("2d"), f = root._s.field
            c.fillStyle = Qt.rgba(0, 128 / 255, 128 / 255, 1); c.fillRect(0, 0, width, height)
            for (let i = 0; i < G.COLS * G.ROWS; i++) {
                const v = G.cell(f, i * 3)
                if (v[0] < 0.004 && Math.abs(f[i * 3 + 1]) + Math.abs(f[i * 3 + 2]) < 0.5) continue
                c.fillStyle = Qt.rgba(v[0], v[1], v[2], 1)
                c.fillRect(i % G.COLS, Math.floor(i / G.COLS), 1, 1)
            }
        }
        onAvailableChanged: requestPaint()
    }
    ShaderEffectSource { id: fieldTex; width: 1; height: 1; visible: false; sourceItem: field; hideSource: true; smooth: true; textureSize: Qt.size(G.COLS, G.ROWS) }

    component Ink: ShaderEffect {
        property var part: ({ first: 0, count: 1, share: 1 })
        anchors.fill: parent
        blending: true
        mesh: GridMesh { resolution: Qt.size(3 * part.count - 1, 1) }
        fragmentShader: Qt.resolvedUrl("../../components/shaders/cybergirl-dot.frag.qsb")
        readonly property var field: fieldTex
        readonly property vector4d hole: root.hole
        readonly property vector2d res: Qt.vector2d(width, height)
        readonly property vector2d at: Qt.vector2d(root.centreX, root.height + 4)
        readonly property real zoom: root.size
        readonly property real time: pose.time
        readonly property real cyc: pose.cyc
        readonly property real since: pose.since
        readonly property real form: pose.form
        readonly property real gone: pose.gone
        readonly property real dpr: Screen.devicePixelRatio
        readonly property real first: part.first
        readonly property real count: part.count
        readonly property real share: part.share
    }
    component Grains: Ink {
        vertexShader: Qt.resolvedUrl("../../components/shaders/cybergirl-grains.vert.qsb")
        property real mask: 0
        readonly property var figure: picture
        property var cover: coverTex
        readonly property real lighten: root.light ? 0.66 : 0.60
        readonly property real bed: Math.min(60, root.height * 0.06)
        readonly property vector4d skin: root.skin
        readonly property vector4d shade: root.shade
        readonly property vector4d glint: root.glint
        readonly property vector2d texels: Qt.vector2d(picture.implicitWidth, picture.implicitHeight)
    }
    Item {
        id: arm
        anchors.fill: parent
        Repeater { model: root.ready ? G.covers(G.share(root.size, root.share)) : []; Grains { required property var modelData; part: modelData; mask: 1; cover: null } }
    }
    ShaderEffectSource { id: coverTex; width: 1; height: 1; visible: false; sourceItem: arm; hideSource: true; smooth: true; live: root.moving; textureSize: Qt.size(Math.ceil(root.width / 3), Math.ceil(root.height / 3)) }

    Item {
        anchors.fill: parent
        visible: root.ready && pose.shown > 0
        Repeater { model: root.ready ? root._parts.body.concat(root._parts.arm) : []; Grains { required property var modelData; part: modelData; opacity: pose.shown } }
        Ink {
            visible: pose.since > 0
            mesh: GridMesh { resolution: Qt.size(1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/cybergirl-glow.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/cybergirl-glow.frag.qsb")
        }
        Repeater {
            model: root.ready && !root.still ? G.smoke(root.share) : []
            Ink {
                required property var modelData
                part: modelData
                visible: pose.since > 0
                vertexShader: Qt.resolvedUrl("../../components/shaders/cybergirl-smoke.vert.qsb")
                readonly property vector4d haze: root.haze
            }
        }
    }
}
