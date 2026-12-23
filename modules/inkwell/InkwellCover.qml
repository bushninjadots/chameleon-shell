import QtQuick
import qs.services

// InkwellCover — a round picture. From a texture (InkwellArt), or from a file of its own (a row of the list). Without a
// graphics card, the square that fits in the circle.
Item {
    id: disc
    property var art: null                       // InkwellArt
    property url url: ""
    property bool note: false                    // no picture: a note on a plain disc
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software
    readonly property bool there: disc.art !== null || img.status === Image.Ready
    readonly property url src: disc.art ? (disc.plain && disc.art.has ? disc.art.url : "") : disc.url
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        visible: !disc.there || disc.plain
        color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.22)
        Text { anchors.centerIn: parent; visible: img.status !== Image.Ready && (disc.note || disc.art !== null && disc.art.note); text: "♪"; color: Theme.text; font.family: Theme.font; font.pixelSize: InkwellState.textMain; Accessible.ignored: true }
    }
    Image {
        id: img
        anchors.centerIn: parent
        width: Math.round(parent.width * 0.68); height: width
        visible: disc.plain
        source: disc.src
        sourceSize: disc.art ? Qt.size(512, 512) : Qt.size(96, 96)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        mipmap: true
    }
    ShaderEffect {
        anchors.fill: parent
        visible: !disc.plain && disc.there
        blending: true
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-cover.frag.qsb")
        Accessible.ignored: true
        readonly property var cover: disc.art ? disc.art.texture : img
        readonly property real _w: disc.art ? 1 : Math.max(1, img.implicitWidth)
        readonly property real _h: disc.art ? 1 : Math.max(1, img.implicitHeight)
        readonly property vector2d crop: Qt.vector2d(Math.min(_w, _h) / _w, Math.min(_w, _h) / _h)
        readonly property real side: width
        readonly property real dots: 0
        readonly property real themed: 0
        readonly property color inkA: Theme.prismPrimary
        readonly property color floorCol: Theme.base
        readonly property color textCol: Theme.text
    }
}
