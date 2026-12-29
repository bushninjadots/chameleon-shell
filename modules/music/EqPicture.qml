import QtQuick
import qs.services
import "../../services/media/EqMath.js" as EQ
import "InkMath.js" as IM

// EqPicture — the picture the equaliser is drawn in, one for each look of the player. Record: the grooves lie in front of
// you as hills of sound. Water: the surface of the sea. Glass: each rib is one pitch. In all of them one bright line is the
// curve. The numbers go to the shader in a small picture of their own: the curve, the levels and the hills' last rows.
Item {
    id: pic
    required property var host
    required property var pane
    readonly property int across: 256
    readonly property int back: 40               // rows of hills
    property var heights: new Array(96).fill(0)   // what is heard, with the curve in it
    property var shown: new Array(256).fill(0)    // the curve as drawn: it glides to the one that is set
    property real time: 10
    property int head: 0
    property real step: 0
    readonly property bool gliding: glide.running

    readonly property var goal: EQ.curve(EqualiserService.on && !EqualiserService.original ? EqualiserService.points : [], across)
    onGoalChanged: { if (Theme.reducedMotion || pane.dragging) { shown = goal; paper.requestPaint() } else glide.restart() }
    NumberAnimation {
        id: glide
        property var from0: []
        target: glide; property: "t"; from: 0; to: 1
        duration: Theme.animMs(260); easing.type: Easing.OutCubic
        property real t: 1
        onStarted: from0 = pic.shown
        onTChanged: { if (!running) return; pic.shown = pic.goal.map((v, i) => glide.from0[i] + (v - glide.from0[i]) * glide.t); paper.requestPaint() }
        onFinished: { pic.shown = pic.goal; paper.requestPaint() }
    }

    // one step of the music; `levels` is before the equaliser, the picture shows what comes out of it
    function tick(dt, levels) {
        time += dt
        const n = levels.length, next = new Array(n), up = Math.min(1, dt * 24), down = Math.min(1, dt * 7)
        for (let i = 0; i < n; i++) {
            const v = (levels[Math.max(0, i - 2)] + 2 * levels[Math.max(0, i - 1)] + 3 * levels[i] + 2 * levels[Math.min(n - 1, i + 1)] + levels[Math.min(n - 1, i + 2)]) / 9
            const w = v > 0.004 ? EQ.clamp(Math.pow(v, 0.62) * 0.92 + EQ.at(shown, EQ.place(pane.freqs[i])) * 0.028, 0, 1.2) : 0
            next[i] = heights[i] + (w - heights[i]) * (w > heights[i] ? up : down)
        }
        heights = next
        step += dt * 15
        if (step >= 1) { step %= 1; head = (head + 1) % back; paper.rows.push(head) }
        paper.requestPaint()
    }
    function level(x) { return EQ.at(heights, Math.log(EQ.hz(x) / 25) / Math.log(720)) }

    Canvas {
        id: paper
        property var rows: []                    // hills that are new since it was drawn
        property var sheet: null
        width: pic.across; height: pic.back + 2
        renderStrategy: Canvas.Immediate
        smooth: false
        antialiasing: false
        onPaint: {
            const c = getContext("2d"), w = pic.across
            if (!sheet) {
                sheet = c.createImageData(w, height)
                for (let r = 2; r < height; r++) for (let i = 0; i < w; i++) EQ.pack(sheet.data, (r * w + i) * 4, 0.3 + pic.shown[i] * 0.019)
            }
            const d = sheet.data, hills = pic.host.look === "record", fresh = rows.length > 0 || !hills
            for (let i = 0; i < w; i++) {
                const v = fresh ? pic.level(i / (w - 1)) : 0
                EQ.pack(d, i * 4, (pic.shown[i] + 20) / 40)
                if (!hills) EQ.pack(d, (w + i) * 4, v / 1.25)
                else for (const r of rows) EQ.pack(d, ((r + 2) * w + i) * 4, 0.3 + pic.shown[i] * 0.019 + Math.pow(v, 1.6) * 0.36 * Math.pow(Math.sin(Math.PI * i / (w - 1)), 0.35))
            }
            rows = []
            c.putImageData(sheet, 0, 0, 0, 0, w, height)      // Qt draws nothing without all of these
        }
    }
    ShaderEffectSource { id: numbers; width: 1; height: 1; visible: false; sourceItem: paper; hideSource: true; smooth: false; textureSize: Qt.size(pic.across, pic.back + 2) }
    ShaderEffect {
        anchors.fill: parent
        blending: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.round(width * less), Math.round(height * less))
        readonly property real less: Math.min(pic.host.ratio, Math.sqrt((InkLevel.light ? 1.2e6 : 2.1e6) / Math.max(1, width * height)))
        property var cover: pic.host.art.texture
        property var song: numbers
        readonly property real unit: pic.host.k
        readonly property real time: pic.time
        readonly property real base: pic.pane.base
        readonly property real one: pic.pane.one
        readonly property real side: pic.pane.side
        readonly property real head: pic.head
        readonly property real step: pic.step
        readonly property real ribs: Math.round((width - 2 * pic.pane.side) / (58 * pic.host.k))
        readonly property vector2d box: Qt.vector2d(width, height)
        readonly property color light: pic.host.accent
        readonly property color ground: pic.host.ground
        fragmentShader: Qt.resolvedUrl("../../components/shaders/player-eq-" + IM.look(pic.host.look) + ".frag.qsb")
    }
}
