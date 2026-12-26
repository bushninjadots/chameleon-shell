pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../lock/Sleeper.js" as Tone
import "Cybergirl.js" as G
import "../../services/media/AlbumInk.js" as A

// AlbumInkFigure — the cover of the song that plays, drawn in grains of ink (components/shaders/album-ink.vert). AlbumInk.js holds
// what it is doing; the pointer loosens it the way it loosens the smoking girl (Cybergirl.js: touch, heal).
Item {
    id: root
    property var look: A.tidy(null)       // the settings
    property string cover: ""             // url of the song's cover; "" while there is none
    property bool playing: false
    property double began: 0              // when the song began, ms since 1970
    property real progress: 0             // of the song, 0..1
    property real level: 0                // of the low end of the sound, 0..1
    property bool still: false            // reduced motion: it is simply there
    property bool buried: false           // windows cover it: it only moves to come, go or change
    property real share: 1                // of the grains: 0.5 with light ink
    property var tones: []                // the wallpaper's colours [body, dim parts, glints]; empty: its own
    property vector4d hole                // x, y, r: the music player's cover
    property point spot: Qt.point(look.x, look.y)       // its middle, as a part of the item; moved by hand before it is saved
    function tone(i) { const t = Tone.tone(tones.length === 3 ? Qt.color(tones[i]) : null); return Qt.vector4d(t[0], t[1], t[2], t[3]) }
    readonly property vector4d skin: tone(0)
    readonly property vector4d shade: tone(1)
    readonly property vector4d glint: tone(2)
    readonly property real side: A.side(look.size, width, height)
    readonly property var _in: A.within(spot.x, spot.y, side, Math.max(1, width), Math.max(1, height))
    readonly property real centreX: _in.x * width
    readonly property real centreY: _in.y * height
    readonly property rect zone: Qt.rect(centreX - side * 0.52, centreY - side * 0.52, side * 1.04, side * 1.04)
    readonly property bool ready: GraphicsInfo.api !== GraphicsInfo.Software && GraphicsInfo.api !== GraphicsInfo.Unknown
    readonly property alias form: pose.form
    readonly property bool up: pose.up
    readonly property bool moving: pose.state > (buried ? 1 : 0) && ready
    readonly property var _s: A.make(G.COLS * G.ROWS)
    readonly property var _grains: A.grains(side, look.grain, share)
    property bool _torn: false
    property real _due: 0
    property var _last: null
    QtObject {
        id: pose
        property int state; property bool up; property int face
        property real time; property real form; property real gone; property real morph; property real wear; property real spin; property real beat; property real ring: 9
        property vector2d lag
    }

    function near(x, y) { return _s.form > 0.15 && Math.abs(x - centreX) < side * 0.55 && Math.abs(y - centreY) < side * 0.55 }
    function disturb() { if (look.stay !== "song" && look.stay !== "wear") { A.call(_s); rouse() } }
    function touch(x, y) {
        const l = _last
        _last = Qt.point(x, y)
        if (!l || still || _s.form <= 0.05) return
        G.touch(_s, l.x, l.y, x, y, width, height, side * 0.13 / 74, near(x, y))
        rouse()
    }
    function away() { _last = null }
    // something changed: take a step, and go on if there is more to do
    function rouse() { if (still) tick(0); else pose.state = 2 }
    function tick(dt) {
        const s = _s, l = look
        G.heal(s, dt)
        pose.state = A.step(s, dt, { cover: cover, playing: playing, age: (Date.now() - began) / 1000, progress: progress, level: level, still: still,
                                     stay: l.stay, secs: l.secs, swap: l.swap, shape: l.shape, rest: l.rest, beat: l.beat })
        const k = still ? 1 : 1 - Math.exp(-dt * 5), x = centreX - pose.lag.x, y = centreY - pose.lag.y
        if (s.form <= 0 || Math.abs(x) + Math.abs(y) < 0.3) pose.lag = Qt.vector2d(centreX, centreY)
        else { pose.lag = Qt.vector2d(pose.lag.x + x * k, pose.lag.y + y * k); if (!still) pose.state = 2 }
        pose.up = s.up; pose.face = s.face; pose.time = s.time; pose.form = s.form; pose.gone = s.gone; pose.morph = s.morph; pose.wear = s.wear; pose.spin = s.spin; pose.beat = s.beat; pose.ring = s.ring
        if (s.torn > 0 || _torn) field.requestPaint()
        _torn = s.torn > 0
        _load()
    }
    // the next cover is read into the picture that is not shown
    function _load() {
        if (!cover || _s.morph > 0 || _s.have[_s.face] === cover) return
        const p = _s.face ? one : two
        if (p.asked !== cover) { _s.have[1 - _s.face] = ""; p.asked = cover }
        if (p.status === Image.Ready && _s.have[1 - _s.face] !== cover) { _s.have[1 - _s.face] = cover; rouse() }
    }
    onCoverChanged: { _load(); rouse() }
    onPlayingChanged: rouse()
    onBeganChanged: rouse()
    onLookChanged: rouse()
    onSpotChanged: rouse()
    onProgressChanged: if (look.stay === "wear") rouse()
    onStillChanged: rouse()
    onSideChanged: rouse()
    Component.onCompleted: { _load(); tick(0) }
    FrameAnimation {
        running: root.moving && root.visible
        onTriggered: {
            root._due += Math.min(0.05, frameTime)
            if (root._due >= (pose.state > 1 ? A.FRAME : A.DRIFT) * 0.6) { const dt = root._due; root._due = 0; root.tick(dt) }
        }
    }
    // without frames nobody counts: with reduced motion, or covered, it still leaves in time
    Timer { interval: 1000; repeat: true; running: root.ready && root.visible && root.look.stay !== "song" && pose.form > 0 && (root.still || root.buried); onTriggered: { root._s.awake = Math.max(0, root._s.awake - 1); root.tick(0) } }

    AlbumInkPicture { id: one; onStatusChanged: root._load() }
    AlbumInkPicture { id: two; onStatusChanged: root._load() }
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

    Repeater {
        model: root.ready && pose.form > 0 ? A.meshes(root._grains.per) : []
        ShaderEffect {
            required property var modelData
            anchors.fill: parent
            blending: true
            Accessible.ignored: true
            mesh: GridMesh { resolution: Qt.size(3 * modelData.count - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/album-ink.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/cybergirl-dot.frag.qsb")
            readonly property var coverA: pose.face ? two : one
            readonly property var coverB: pose.face ? one : two
            readonly property vector2d cropA: coverA.crop
            readonly property vector2d cropB: coverB.crop
            readonly property var field: fieldTex
            readonly property vector4d hole: root.hole
            readonly property vector2d res: Qt.vector2d(width, height)
            readonly property vector2d at: Qt.vector2d(root.centreX, root.centreY)
            readonly property vector2d lag: pose.lag
            readonly property real side: root.side
            readonly property real time: pose.time
            readonly property real form: pose.form
            readonly property real gone: pose.gone
            readonly property real morph: pose.morph
            readonly property real wear: pose.wear
            readonly property real spin: pose.spin
            readonly property real shape: A.SHAPES.indexOf(root.look.shape)
            readonly property real way: root.look.from === "player" && root.hole.z <= 0 ? 0 : A.WAYS.indexOf(root.look.from)       // no player on the desktop: from the ash
            readonly property real loose: root.look.loose
            readonly property real power: root.look.power
            readonly property real beat: pose.beat
            readonly property real ring: pose.ring
            readonly property real grain: root._grains.grain
            readonly property real per: root._grains.per
            readonly property real first: modelData.first
            readonly property real count: modelData.count
            readonly property real dpr: Screen.devicePixelRatio
            readonly property vector4d skin: root.skin
            readonly property vector4d shade: root.shade
            readonly property vector4d glint: root.glint
        }
    }
}
