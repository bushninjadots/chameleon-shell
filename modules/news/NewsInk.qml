import QtQuick
import qs.services
import "../../services/news/NewsWords.js" as Words

// NewsInk — "Ink words": what is being said, a few words at a time, made of ink that flies apart and becomes the next ones
// (shaders/news-words.vert). As they land, the sharp text takes over. Only with a graphics card and motion; else NewsCaption.
Item {
    id: root
    property bool here: true
    property bool upturned: false
    readonly property int most: Math.max(8, Math.floor(width / Math.max(1, meter.advanceWidth / 10)))
    readonly property var parts: here && NewsVoice.now ? Words.groups(NewsVoice.now.words, Math.min(18, most)) : []
    readonly property int part: Words.groupAt(parts, NewsVoice.at + 0.12)
    property var shown: ({ t: 0, words: [], text: "" })
    property vector4d was: Qt.vector4d(0, 0, 0, 0)
    property string old: ""
    property real come: 1
    onPartChanged: take()
    onPartsChanged: take()
    function take() {
        const g = parts[part]
        if (!g || g === shown) return
        old = shown.text
        was = old ? Qt.vector4d(face.x, face.y, face.width, face.height) : Qt.vector4d(0, 0, 0, 0)
        const next = parts[part + 1], left = (next ? next.t : NewsVoice.now.secs) - g.t
        shown = g
        fly.duration = Math.round(1000 * Math.max(0.16, Math.min(0.42, left * 0.6)))      // the voice sets the pace, not the motion setting
        fly.restart()
        tex.scheduleUpdate()
    }
    NumberAnimation { id: fly; target: root; property: "come"; from: 0; to: 1 }
    implicitHeight: Math.ceil(meter.height) + 4
    TextMetrics { id: meter; text: "0123456789"; font: face.font }

    Text {
        anchors.centerIn: parent
        visible: NewsVoice.waiting
        text: qsTr("Getting the voice ready…"); color: Theme.textSecondary
        font { family: Theme.fontMono; pixelSize: Theme.sizeLg }
    }
    Text {      // the words before let go at once
        x: root.was.x; y: root.was.y; width: root.was.z; height: root.was.w
        visible: opacity > 0
        opacity: NewsVoice.waiting ? 0 : 0.88 * (1 - Words.smooth(0, 0.3, root.come))
        textFormat: Text.PlainText; text: root.old; color: Theme.text; font: face.font; elide: Text.ElideRight
        Accessible.ignored: true
    }
    Text {
        id: face
        x: Math.round((root.width - width) / 2); y: Math.round((root.height - height) / 2)
        width: Math.min(root.width, Math.ceil(implicitWidth)); elide: Text.ElideRight
        opacity: NewsVoice.waiting ? 0 : 0.92 * Words.smooth(0.72, 1, root.come)
        textFormat: Text.PlainText
        text: root.shown.text
        color: Theme.text
        font { family: Theme.fontMono; pixelSize: Theme.sizeXl; weight: Font.Bold; features: ({ calt: 0, liga: 0 }) }
        onTextChanged: tex.scheduleUpdate()
        onWidthChanged: tex.scheduleUpdate()
    }
    // the same words for the ink to read, always in full
    Item {
        id: plate
        width: face.width; height: face.height
        Text { anchors.fill: parent; textFormat: Text.PlainText; text: root.shown.text; color: Theme.text; font: face.font; elide: Text.ElideRight; Accessible.ignored: true }
    }
    ShaderEffectSource {
        id: tex
        width: 1; height: 1; visible: false
        sourceItem: plate; hideSource: true
        live: false
        textureSize: Qt.size(Math.max(2, Math.round(plate.width * 2)), Math.max(2, Math.round(plate.height * 2)))
        smooth: true
    }
    ShaderEffect {
        id: ink
        anchors.fill: parent
        visible: root.here && root.shown.text !== "" && !NewsVoice.waiting && opacity > 0
        opacity: 1 - 0.75 * Words.smooth(0.8, 1, root.come)
        blending: true
        Accessible.ignored: true
        readonly property int grains: Math.round(5600 * InkLevel.share)
        readonly property real step: Math.max(InkLevel.light ? 1.5 : 1.05, Math.sqrt(face.width * face.height / grains) * 1.01)
        mesh: GridMesh { resolution: Qt.size(3 * ink.grains - 1, 1) }
        vertexShader: Qt.resolvedUrl("../../components/shaders/news-words.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
        property var pic: tex
        property vector4d box: Qt.vector4d(face.x, face.y, face.width, face.height)
        property vector4d was: root.was
        property color ink: Theme.text
        property color spark: Theme.prismPrimary
        property vector2d grid: Qt.vector2d(Math.floor(face.width / step), Math.floor(face.height / step))
        property real cols: 3 * grains
        property real come: root.come
        property real time: visible ? NewsVoice.time : 0
        property real loud: NewsVoice.loud
        property real grain: step * 1.1
        property real side: root.upturned ? -1 : 1
    }
}
