// SleeperFigure — a drift of ash that gathers into a horned figure when it is disturbed, comes apart under the pointer
// and gathers again. Used by the desktop (modules/sleeper/SleeperLayer.qml) and the lock (SealFace.qml); the motion is Sleeper.js.
// The figure is not in the repo: tools/sleeper-install.sh puts its grains in ~/.local/share/chameleon. tools/sleeper-figure.py makes
// others there from any picture; those have no jaw, and eyes only where somebody put them.
// No qs.* imports: the lock runs as its own Quickshell config.
import QtQuick
import Quickshell
import Quickshell.Io
import "Sleeper.js" as S

Item {
    id: root
    property bool still: false           // reduced motion: he is simply there
    property bool running: true
    property real share: 1               // of his grains: 0.5 with light ink
    property real size: height * 0.43    // his height
    property real centreX: width / 2
    property real centreY: height - size * 0.44
    property real bed: 46                // how high the ash he rises from lies (seen only on his way up or down)
    property vector4d hole               // x, y, r: a round thing in front of him, kept clear of grains
    property real goal: 0                // how far he gathers on his own, 0..1
    property string mode: ""             // "in" | "out": the lock breathes the desktop in, or out again
    property real q: 0                   // how far that breath is, 0..1
    property bool locked: false
    property var tones: []               // the wallpaper's colours [body, dim parts, glints]; empty: pale as ash
    function tone(i) { const t = S.tone(tones.length === 3 ? Qt.color(tones[i]) : null); return Qt.vector4d(t[0], t[1], t[2], t[3]) }
    readonly property vector4d skin: tone(0)
    readonly property vector4d shade: tone(1)
    readonly property vector4d glint: tone(2)
    readonly property bool ready: picture.status === Image.Ready && GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.Unknown
    readonly property bool moving: _moving && ready
    readonly property point mouth: { const m = S.mouth(pose, worn.eyes); return Qt.point(m.x, m.y) }
    property var pose: S.hold(_s, size, centreX, centreY, "", 0, locked, still)
    property var _s: S.make(Math.random() * 20)
    property bool led: false             // someone else steps `_s` (the lock's InkSeal, for every screen at once) and counts `beat`
    property int beat: 0
    signal asked()                       // …and wants to know when he is disturbed
    property bool _moving: false
    property var _last: null

    function disturb(secs) { if (!still) { S.disturb(_s, secs); wake() } }
    function startle() { if (!still) { S.startle(_s); wake() } }
    // is this point on him, or near enough to notice?
    function near(x, y) { return _s.form > 0.15 && Math.hypot((x - centreX) / (size * 0.80), (y - centreY) / (size * 0.5)) < 1.25 }
    function touch(x, y) {
        const l = _last
        _last = Qt.point(x, y)
        if (!l || still || _s.form <= 0.05) return
        S.touch(_s, l.x, l.y, x, y, size * 0.13)
        wake()
    }
    function away() { _last = null }
    function wake() { if (led) asked(); else if (still) tick(0); else _moving = true }
    function tick(dt) {
        _s.box = { x: centreX - size, y: centreY - size * 0.56, w: size * 2, h: size * 1.12 }
        if (!led) _moving = S.step(_s, dt, goal, false, still)
        pose = S.hold(_s, size, centreX, centreY, mode, q, locked, still)
        if (_s.torn > 0 || _torn) field.requestPaint()
        _torn = _s.torn > 0
    }
    property bool _torn: false
    property real _due: 0                // time since the last picture of him
    onBeatChanged: tick(0)
    onGoalChanged: wake()
    onModeChanged: tick(0)
    onStillChanged: wake()
    onSizeChanged: tick(0)
    onCentreXChanged: tick(0)
    onCentreYChanged: tick(0)
    Component.onCompleted: wake()
    FrameAnimation { running: root._moving && root.running && root.ready && root.visible; onTriggered: { root._due += Math.min(0.05, frameTime); if (root._due >= S.FRAME * 0.6) { const dt = root._due; root._due = 0; root.tick(dt) } } }

    // the installer writes a line beside the picture, so a missing one is no error and a new one shows up at once
    readonly property string folder: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/chameleon"
    property var worn: ({ id: "", eyes: undefined })
    readonly property string file: worn.id ? folder + "/figures/" + worn.id + ".png" : folder + "/sleeper-figure.png"
    property bool installed: false
    FileView {
        path: root.folder + "/sleeper-figure.png.ok"
        blockLoading: true; printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: { root.worn = S.worn(text()); root.installed = true }
        onLoadFailed: root.installed = false
    }
    Image {
        id: picture
        visible: false; asynchronous: !root.locked; smooth: false; mipmap: false
        source: root.installed ? "file://" + root.file : ""
    }
    // how far the grains around each spot are loosened, as a small picture: red holds the coarse part, green the fine one
    Canvas {
        id: field
        width: S.COLS; height: S.ROWS
        renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        onPaint: {                       // cell by cell: putImageData draws nothing here
            const c = getContext("2d"), f = root._s.field
            c.fillStyle = "black"; c.fillRect(0, 0, width, height)
            for (let i = 0; i < S.COLS * S.ROWS; i++) {
                const v = Math.min(0.9999, f[i * 2 + 1]) * 255, n = Math.floor(v)
                if (v < 0.5) continue
                c.fillStyle = Qt.rgba(n / 255, Math.floor((v - n) * 255) / 255, 0, 1)
                c.fillRect(i % S.COLS, Math.floor(i / S.COLS), 1, 1)
            }
        }
        onAvailableChanged: requestPaint()
    }
    ShaderEffectSource { id: fieldTex; width: 1; height: 1; visible: false; sourceItem: field; hideSource: true; smooth: true; textureSize: Qt.size(S.COLS, S.ROWS) }

    Repeater {
        model: root.ready ? S.meshes(S.draws(root.size, Math.ceil(picture.implicitWidth * picture.implicitHeight / 2 / S.BLOCK), root.share)) : []
        ShaderEffect {
            required property var modelData
            anchors.fill: parent
            visible: opacity > 0
            opacity: S.shown(root.pose)
            blending: true
            mesh: GridMesh { resolution: Qt.size(3 * S.BLOCK / 2 - 1, 1) }
            vertexShader: Qt.resolvedUrl("sleeper-grains.vert.qsb")
            fragmentShader: Qt.resolvedUrl("inkwell-dot.frag.qsb")
            readonly property var figure: picture
            readonly property var field: fieldTex
            readonly property vector4d at: Qt.vector4d(root.pose.x, root.pose.y, root.pose.k * S.ASPECT, root.pose.k)
            readonly property vector4d grid: Qt.vector4d(root.centreX - root.size, root.centreY - root.size * 0.56, root.size * 2, root.size * 1.12)
            readonly property vector4d hole: root.hole
            readonly property vector2d res: Qt.vector2d(width, height)
            readonly property vector2d texels: Qt.vector2d(picture.implicitWidth, picture.implicitHeight)
            readonly property real block: modelData[0]
            readonly property real first: modelData[1]
            readonly property real bed: root.bed
            readonly property real time: root._s.time + 0 * root.pose.k      // read again with every new pose
            readonly property real light: root.pose.light
            readonly property real form: root.pose.form
            readonly property real grain: Math.max(1 / Screen.devicePixelRatio, root.pose.k * 0.0018) * 1.3 / Math.sqrt(root.share)      // fewer grains (S.draws), a little larger
            readonly property real shed: root.pose.shed
            readonly property real yaw: root.pose.yaw
            readonly property real pitch: root.pose.pitch
            readonly property real jaw: root.worn.id ? 0 : root.pose.jaw
            readonly property real curl: root.pose.curl
            readonly property vector4d skin: root.skin
            readonly property vector4d shade: root.shade
            readonly property vector4d glint: root.glint
        }
    }
    ShaderEffect {
        id: eyes
        anchors.fill: parent
        visible: root.ready && lit > 0.01 && (!root.worn.id || root.worn.eyes.length === 2)
        fragmentShader: Qt.resolvedUrl("sleeper-gaze.frag.qsb")
        readonly property var a: S.eye(root.pose, false, root.worn.eyes)
        readonly property var b: S.eye(root.pose, true, root.worn.eyes)
        readonly property vector2d res: Qt.vector2d(width, height)
        readonly property vector2d eyeL: Qt.vector2d(a.x, a.y)
        readonly property vector2d eyeR: Qt.vector2d(b.x, b.y)
        readonly property real lit: root.pose.lid * (1 - Math.min(1, 1.5 * S.loose(root._s, (a.x + b.x) / 2, (a.y + b.y) / 2)))
        readonly property vector4d glint: root.glint
        readonly property real rad: Math.max(1.1, root.pose.k * 0.005)
    }
}
