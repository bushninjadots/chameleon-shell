import QtQuick
import qs.services

// InkwellArt — one album cover as a texture: the picture itself, or drawn once in grains ("always ink", "theme ink"), or
// ink in the theme's own colours when a song has none. The player keeps two: the one on show and the one to come.
Item {
    id: art
    property url url: ""
    property bool note: true                     // off while nothing plays: plain ink
    property string mode: "sharp"                // sharp | ink | theme
    readonly property bool has: String(art.url) !== "" && img.status !== Image.Error
    readonly property bool ready: img.status !== Image.Loading
    readonly property alias texture: tex
    readonly property bool grains: art.mode !== "sharp" && GraphicsInfo.api !== GraphicsInfo.Software
    width: 512; height: 512
    onModeChanged: tex.scheduleUpdate()
    onHasChanged: tex.scheduleUpdate()
    onNoteChanged: tex.scheduleUpdate()
    Connections { target: Theme; function onPrismPrimaryChanged() { tex.scheduleUpdate() } }

    Item {
        id: flat                                 // hidden by its texture: an Image inside an invisible item never uploads
        anchors.fill: parent
        InkwellNoCover { anchors.fill: parent; visible: !art.has; note: art.note }
        Image {
            id: img
            anchors.fill: parent
            visible: art.has
            source: art.url
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(512, 512)
            asynchronous: true
            smooth: true
            mipmap: true
            onStatusChanged: tex.scheduleUpdate()
        }
    }
    ShaderEffectSource { id: raw; width: 512; height: 512; visible: false; sourceItem: art.grains ? flat : null; hideSource: true; textureSize: Qt.size(512, 512); smooth: true }
    ShaderEffect {
        id: inked
        anchors.fill: parent
        visible: art.grains
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-cover.frag.qsb")
        readonly property var cover: raw
        readonly property color inkA: Theme.prismPrimary
        readonly property color floorCol: Theme.base
        readonly property color textCol: Theme.text
        readonly property vector2d crop: Qt.vector2d(1, 1)
        readonly property real side: 512
        readonly property real dots: 72
        readonly property real themed: art.mode === "theme" ? 1 : 0
    }
    ShaderEffectSource { id: tex; width: 512; height: 512; visible: false; sourceItem: art.grains ? inked : flat; hideSource: true; live: false; textureSize: Qt.size(512, 512); mipmap: true; smooth: true }
}
