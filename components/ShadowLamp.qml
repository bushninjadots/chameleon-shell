import QtQuick
import qs.services

// ShadowLamp — the mouse as a lamp over a dark wallpaper, where a dark shadow would not show otherwise (services/ShadowLight.qml).
// Fills a display; `at` is the lamp's place on it.
Item {
    id: root
    property point at
    property color glow: Theme.prismPrimary
    property bool raw: true
    readonly property string path: WallpaperService.current
    onPathChanged: raw = true
    function url(p) { return !p ? "" : p.indexOf("file://") === 0 ? p : "file://" + p.split("/").map(encodeURIComponent).join("/") }
    Accessible.ignored: true

    Image {
        id: wall
        visible: false
        anchors.fill: parent
        source: root.url(root.raw ? root.path : WallpaperService.thumbFor(root.path))
        sourceSize: Qt.size(Math.min(1280, root.width), Math.min(720, root.height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        onStatusChanged: if (status === Image.Error) root.raw = false        // a film: its still
    }
    ShaderEffectSource { id: picture; visible: false; sourceItem: wall; textureSize: Qt.size(1280, Math.round(1280 * root.height / Math.max(1, root.width))); smooth: true }
    ShaderEffect {
        visible: wall.status === Image.Ready && GraphicsInfo.api !== GraphicsInfo.Software
        width: 1300; height: 1300
        x: root.at.x - width / 2; y: root.at.y - height / 2
        readonly property var wall: picture
        readonly property vector4d view: Qt.vector4d(x / root.width, y / root.height, width / root.width, height / root.height)
        readonly property vector4d glow: Qt.vector4d(root.glow.r, root.glow.g, root.glow.b, 1)
        fragmentShader: Qt.resolvedUrl("shaders/shadow-lamp.frag.qsb")
    }
}
