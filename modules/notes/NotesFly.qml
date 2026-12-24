import QtQuick
import qs.services

// NotesFly — one line of words on its way as ink (shaders/notes-fly.vert): into the pen on the bar, down to its row, or apart.
// The words are a copy of the real ones, so the real ones can change at once. Does nothing with less motion or without a GPU.
Item {
    id: fly
    property var words: ({ text: "", font: Qt.font({ family: Theme.font }), color: Theme.text })
    property rect box: Qt.rect(0, 0, 1, 1)
    property point to: Qt.point(0, 0)
    property real fold: 0
    property real gone: 0
    property real arc: 0
    property real amp: 12
    property real du: 1
    property real q: 0
    property real time: 0
    property bool busy: false
    property var then: null
    readonly property bool plain: InkLevel.plain || GraphicsInfo.api === GraphicsInfo.Software
    readonly property int grains: 16000
    readonly property real dpr: Math.min(2, Math.max(1, Screen.devicePixelRatio))
    readonly property real cell: Math.max(1 / fly.dpr / Math.sqrt(InkLevel.share), Math.sqrt(fly.box.width * fly.box.height / (5 * fly.grains)))      // one grain to a pixel, while there are enough
    readonly property size grid: Qt.size(Math.max(1, Math.floor(fly.box.width / fly.cell)), Math.max(1, Math.floor(fly.box.height / fly.cell)))
    readonly property int blocks: Math.max(1, Math.ceil(fly.grid.width * fly.grid.height / fly.grains))

    // words: { text, font, color, x, y, w, h } where they stand now; then(): called when they have arrived
    function send(words, to, o, then) {
        fly.finish()
        if (fly.plain || !words || !(words.w > 1) || !(words.h > 1)) { if (then) then(); return }
        fly.words = words
        fly.box = Qt.rect(Math.round(words.x * fly.dpr) / fly.dpr, Math.round(words.y * fly.dpr) / fly.dpr, Math.ceil(words.w) + 2, Math.ceil(words.h))
        fly.to = to
        fly.fold = o.fold || 0; fly.gone = o.gone || 0; fly.arc = o.arc || 0; fly.amp = o.amp || 12
        fly.du = (o.du || 1) * Math.max(0.4, Theme.motionSpeed)
        fly.q = 0; fly.time = Math.random() * 40
        fly.then = then || null
        fly.busy = true
    }
    function pour(words, point, then) { fly.send(words, point, { fold: 1, arc: -46, amp: 15, du: 1.2 }, then) }
    function carry(words, point, then) { fly.send(words, Qt.point(point.x - words.x, point.y - words.y), { arc: -34, du: 0.9 }, then) }
    function fall(words, far) { fly.send(words, far ? Qt.point(30, 90) : Qt.point(10, 70), { gone: 1, amp: 20, du: 0.95 }, null) }
    function finish() {
        const f = fly.then
        fly.then = null
        fly.busy = false
        if (f) f()
    }
    FrameAnimation {
        running: fly.busy
        onTriggered: {
            const dt = Math.min(0.1, frameTime)
            fly.time += dt
            fly.q += dt / fly.du
            if (fly.q >= 1) fly.finish()
        }
    }
    Item {
        id: copy
        visible: fly.busy
        width: fly.box.width; height: fly.box.height
        clip: true
        Text {
            width: fly.words.wrap ? fly.box.width : implicitWidth
            textFormat: Text.PlainText
            wrapMode: fly.words.wrap ? Text.Wrap : Text.NoWrap
            text: fly.words.text
            font: fly.words.font
            color: fly.words.color
            lineHeight: fly.words.line || 1
        }
    }
    ShaderEffectSource { id: tex; width: 1; height: 1; visible: false; sourceItem: fly.busy ? copy : null; hideSource: fly.busy; textureSize: Qt.size(fly.box.width * fly.dpr, fly.box.height * fly.dpr) }
    Repeater {
        model: fly.busy ? Math.ceil(fly.grid.width * fly.grid.height * 2 / fly.grains) : 0
        ShaderEffect {
            required property int index
            anchors.fill: parent
            blending: true
            Accessible.ignored: true
            readonly property var pic: tex
            readonly property vector4d box: Qt.vector4d(fly.box.x, fly.box.y, fly.box.width, fly.box.height)
            readonly property color tint: fly.words.color
            readonly property color hot: Theme.signal
            readonly property vector2d to: Qt.vector2d(fly.to.x, fly.to.y)
            readonly property vector2d grid: Qt.vector2d(fly.grid.width, fly.grid.height)
            readonly property real block: Math.floor(index / 2)       // a mesh holds half a block (shaders/grain.glsl)
            readonly property real first: index % 2 * fly.grains / 2
            readonly property real q: fly.q
            readonly property real time: fly.time
            readonly property real grain: fly.box.width / fly.grid.width
            readonly property real amp: fly.amp
            readonly property real arc: fly.arc
            readonly property real fold: fly.fold
            readonly property real gone: fly.gone
            mesh: GridMesh { resolution: Qt.size(3 * fly.grains / 2 - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/notes-fly.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
        }
    }
}
