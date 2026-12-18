// LockOrb — Arrival Monolith hero for the standalone lock: the Inkform C-ring (GPU shader, or a Shape arc on the
// software renderer) holding the clock, the date and the AUTH // USER eyebrow. Each keystroke sheds a few ink grains
// along the rim and gives the ring a short pulse. Nothing animates at rest: the grain clock runs only while grains live.
// No qs.* imports: the lock runs as its own Quickshell config.
import QtQuick
import QtQuick.Shapes

Item {
    id: orb
    property real size: 248
    property color cBase: "black"
    property color cSurface: "black"
    property color cText: "white"
    property color cTextSecondary: "gray"
    property color cSignal: "white"
    property color cNominal: "white"
    property color cWarn: "white"
    property color cLine: "gray"
    property string phase: "idle"        // idle | bad | ok
    property bool reducedMotion: false
    property bool busy: false
    property int passLen: 0
    property string timeText: ""
    property string dateText: ""
    property string authLabel: ""
    property string font: "JetBrains Mono"

    width: size; height: size
    readonly property color accent: phase === "bad" ? cWarn : phase === "ok" ? cNominal : cSignal
    readonly property real ringR: size * 0.36
    property real pulse: 0
    property real _ms: 0
    property real _t: 1.8
    property vector2d _mp: Qt.vector2d(-999, -999)
    property vector2d _mv: Qt.vector2d(0, 0)
    property vector2d _lastPtrGrain: Qt.vector2d(-999, -999)
    readonly property bool gpu: GraphicsInfo.api !== GraphicsInfo.Software

    // ── keystroke ink shed ──
    property var _ps: []
    property int _count: 0
    property int _prevLen: 0
    property int _seed: 1
    function _rnd() { _seed = (_seed * 1103515245 + 12345) % 2147483648; return _seed / 2147483648 }
    onPassLenChanged: {
        if (passLen > _prevLen && !reducedMotion) shed()
        _prevLen = passLen
    }
    function shed() {
        const n = 5 + Math.floor(_rnd() * 3), ps = _ps.slice(Math.max(0, _ps.length + n - 48))
        const base = _rnd() * Math.PI * 1.6 + 0.35          // stay on the C, clear of its opening on the right
        for (let i = 0; i < n; i++) {
            const a = base + (_rnd() - 0.5) * 0.7, sp = 18 + _rnd() * 34
            ps.push({ x: size / 2 + Math.cos(a) * ringR, y: size / 2 + Math.sin(a) * ringR * 0.94,
                      vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, life: 0.22 + _rnd() * 0.13, age: 0, r: 0.8 + _rnd() * 1.1, prism: i % 3 === 0 })
        }
        _ps = ps; _count = ps.length
        pulseAnim.restart()
        grains.requestPaint()
    }
    function wakeGrains(px, py) {
        const ps = _ps.slice(Math.max(0, _ps.length + 3 - 48)), ang = Math.atan2(py - size / 2, px - size / 2)
        for (let i = 0; i < 3; i++) {
            const a = ang + (_rnd() - 0.5) * 0.6, sp = 14 + _rnd() * 28
            ps.push({ x: px + (_rnd() - 0.5) * 4, y: py + (_rnd() - 0.5) * 4,
                      vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, life: 0.22 + _rnd() * 0.13, age: 0, r: 0.8 + _rnd() * 1.1, prism: i === 0 })
        }
        _ps = ps; _count = ps.length; grains.requestPaint()
    }
    onVisibleChanged: if (!visible) { _ms = 0; _mp = Qt.vector2d(-999, -999); _mv = Qt.vector2d(0, 0); _ps = []; _count = 0 }
    Item {
        anchors.fill: parent; anchors.margins: -36
        HoverHandler {
            id: hh; enabled: orb.visible && !orb.reducedMotion; blocking: false
            onHoveredChanged: if (hovered) {
                orb._mp = Qt.vector2d(point.position.x - 36, point.position.y - 36)
                orb._lastPtrGrain = orb._mp
            } else { orb._mv = Qt.vector2d(0, 0) }
            onPointChanged: if (hovered) {
                const p = Qt.vector2d(point.position.x - 36, point.position.y - 36)
                if (orb._mp.x > -500) {
                    const vx = Math.max(-24, Math.min(24, p.x - orb._mp.x)), vy = Math.max(-24, Math.min(24, p.y - orb._mp.y))
                    orb._mv = Qt.vector2d(orb._mv.x * 0.5 + vx * 0.5, orb._mv.y * 0.5 + vy * 0.5)
                }
                orb._mp = p
                if (Math.hypot(p.x - orb._lastPtrGrain.x, p.y - orb._lastPtrGrain.y) > 14
                    && Math.abs(Math.hypot(p.x - orb.size / 2, p.y - orb.size / 2) - orb.ringR) < 34) {
                    orb._lastPtrGrain = p; orb.wakeGrains(p.x, p.y)
                }
            }
        }
    }
    SequentialAnimation {
        id: pulseAnim
        NumberAnimation { target: orb; property: "pulse"; to: 1; duration: 70; easing.type: Easing.OutCubic }
        NumberAnimation { target: orb; property: "pulse"; to: 0; duration: 150; easing.type: Easing.OutQuad }
    }
    FrameAnimation {
        running: orb.visible && !orb.reducedMotion && (orb._count > 0 || hh.hovered || orb._ms > 0.005 || Math.hypot(orb._mv.x, orb._mv.y) > 0.05)
        onTriggered: {
            const dt = Math.min(0.05, frameTime), target = hh.hovered ? 1.0 : 0.0
            const s = orb._ms + (target - orb._ms) * Math.min(1, dt * 10)
            orb._ms = Math.abs(target - s) < 0.004 ? target : s
            const dk = Math.pow(0.84, dt * 60), nvx = orb._mv.x * dk, nvy = orb._mv.y * dk
            orb._mv = Math.hypot(nvx, nvy) < 0.05 ? Qt.vector2d(0, 0) : Qt.vector2d(nvx, nvy)
            if (hh.hovered || orb._ms > 0.005) orb._t += dt
            if (orb._count > 0 || grains.stale) {
                const out = []
                for (const p of orb._ps) {
                    p.age += dt
                    if (p.age >= p.life) continue
                    p.x += p.vx * dt; p.y += p.vy * dt; p.vx *= 0.92; p.vy *= 0.92
                    out.push(p)
                }
                orb._ps = out; orb._count = out.length
                grains.requestPaint()
            }
        }
    }

    // ── the C-ring ──
    ShaderEffectSource {   // the ring shader samples a wallpaper; the lock has none, so a 1×1 stand-in (hasBgTex 0)
        id: noTex
        width: 1; height: 1; visible: false; live: false
        sourceItem: Rectangle { width: 1; height: 1; color: "transparent" }
    }
    ShaderEffect {
        visible: orb.gpu
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("inkform-ring.frag.qsb")
        readonly property vector2d res: Qt.vector2d(width, height)
        readonly property vector2d ringCenter: Qt.vector2d(width / 2, height / 2)
        readonly property real ringRadius: orb.ringR + orb.pulse * 6
        readonly property real time: orb._t
        readonly property real ringAlpha: (orb.busy ? 0.7 : 0.9) + orb.pulse * 0.1
        readonly property real mouseStrength: orb._ms
        readonly property vector2d mousePos: orb._mp
        readonly property color baseColor: Qt.rgba(orb.cBase.r, orb.cBase.g, orb.cBase.b, 0.12)
        readonly property color inkColor: orb.cText
        readonly property color primaryColor: orb.accent
        readonly property color secondaryColor: Qt.tint(orb.accent, Qt.rgba(orb.cText.r, orb.cText.g, orb.cText.b, 0.35))
        readonly property color tertiaryColor: orb.cTextSecondary
        readonly property real hasBgTex: 0
        readonly property var bgTex: noTex
        readonly property vector2d mouseVel: orb._mv
        // Standalone lock: only local authentication state can change the seal.
        readonly property real glyphMode: orb.phase === "bad" ? 6 : orb.phase === "ok" ? 7 : orb.busy ? 3 : 1
    }
    Shape {   // software renderer: a clean C arc, open on the right like the shader's
        visible: !orb.gpu
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: orb.accent
            strokeWidth: 3 + orb.pulse * 2
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: orb.size / 2; centerY: orb.size / 2
                radiusX: orb.ringR + orb.pulse * 6; radiusY: (orb.ringR + orb.pulse * 6) * 0.94
                startAngle: 20; sweepAngle: 320
            }
        }
    }
    Canvas {
        id: grains
        anchors.fill: parent
        property bool stale: false
        visible: orb._count > 0 || stale
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            for (const p of orb._ps) {
                const k = 1 - p.age / p.life
                ctx.globalAlpha = k * 0.85
                ctx.fillStyle = p.prism ? orb.accent : orb.cText
                ctx.beginPath(); ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2); ctx.fill()
            }
            stale = orb._count > 0
        }
    }

    // ── centre readout ──
    Column {
        anchors.centerIn: parent
        width: orb.ringR * 1.6
        spacing: 4
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: orb.authLabel; color: orb.cTextSecondary
            font { family: orb.font; pixelSize: 8; weight: Font.Bold; letterSpacing: 1.2; features: { "tnum": 1 } }
            elide: Text.ElideRight
        }
        Text {
            width: parent.width; height: 48; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: orb.timeText; color: orb.cText
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20
            font { family: orb.font; pixelSize: 40; weight: Font.Bold; features: { "tnum": 1 } }
        }
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: orb.dateText; color: orb.cTextSecondary
            font { family: orb.font; pixelSize: 9; weight: Font.Bold; letterSpacing: 0.8; features: { "tnum": 1 } }
            elide: Text.ElideRight
        }
    }
}
