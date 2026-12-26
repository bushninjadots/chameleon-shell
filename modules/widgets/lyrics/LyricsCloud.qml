pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// LyricsCloud — words as grains (shaders/notes-fly.vert, its way of coming apart): q 0 they are the words, q 1 they are
// gone. Runs either way.
Item {
    id: cloud
    required property var ink
    property var words: null                     // { text, px, x, y, w, h } (LyricsBig)
    property real q: 0
    property int drift: 1                        // which way they come from or go: 1 below, -1 above
    readonly property bool on: ink.busy && words !== null
    readonly property int part: 8000             // grains of one mesh; two meshes are a block (shaders/grain.glsl)
    readonly property real dpr: Math.min(2, Math.max(1, Screen.devicePixelRatio))
    readonly property real pad: Math.ceil((words?.px ?? 0) * 0.12)
    readonly property rect box: words ? Qt.rect(words.x - pad, words.y - pad, words.w + 2 * pad, words.h + 2 * pad) : Qt.rect(0, 0, 1, 1)
    readonly property real cell: Math.max(1 / dpr, Math.sqrt(box.width * box.height / (6 * part * InkLevel.share)))
    readonly property size grid: Qt.size(Math.max(1, Math.floor(box.width / cell)), Math.max(1, Math.floor(box.height / cell)))

    Item {
        id: copy
        visible: cloud.on
        width: cloud.box.width; height: cloud.box.height
        Text {
            x: cloud.pad; y: cloud.pad; width: cloud.words?.w ?? 0
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            horizontalAlignment: cloud.ink.centred ? Text.AlignHCenter : Text.AlignLeft
            text: cloud.words?.text ?? ""
            color: cloud.ink.host.widgetInk.text
            lineHeight: cloud.ink.leading
            font { family: Theme.fontDisplay; pixelSize: cloud.words?.px ?? Theme.sizeXl; weight: Font.ExtraBold; letterSpacing: -(cloud.words?.px ?? 0) * 0.02 }
            Accessible.ignored: true
        }
    }
    ShaderEffectSource { id: tex; width: 1; height: 1; visible: false; sourceItem: cloud.on ? copy : null; hideSource: cloud.on; textureSize: Qt.size(cloud.box.width * cloud.dpr, cloud.box.height * cloud.dpr) }
    Repeater {
        model: cloud.on ? Math.ceil(cloud.grid.width * cloud.grid.height / cloud.part) : 0
        ShaderEffect {
            required property int index
            anchors.fill: parent
            blending: true
            Accessible.ignored: true
            readonly property var pic: tex
            readonly property vector4d box: Qt.vector4d(cloud.box.x, cloud.box.y, cloud.box.width, cloud.box.height)
            readonly property color tint: cloud.ink.host.widgetInk.text
            readonly property color hot: cloud.ink.host.accentPrimary
            readonly property vector2d to: Qt.vector2d(cloud.drift * -10, cloud.drift * Math.min(56, 16 + cloud.box.height * 0.2))
            readonly property vector2d grid: Qt.vector2d(cloud.grid.width, cloud.grid.height)
            readonly property real block: Math.floor(index / 2)
            readonly property real first: index % 2 * cloud.part
            readonly property real q: cloud.q
            readonly property real time: cloud.ink.time
            readonly property real grain: cloud.box.width / cloud.grid.width + 0.5      // a little over, so no seams show between them
            readonly property real amp: 18
            readonly property real arc: 0
            readonly property real fold: 0
            readonly property real gone: 1
            mesh: GridMesh { resolution: Qt.size(3 * cloud.part - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../../components/shaders/notes-fly.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../../components/shaders/inkwell-dot.frag.qsb")
        }
    }
}
