import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// GlassRefraction — SDF optical edge refraction (chameleon-vzd, adapted from liquid-glass Refraction.qml).
// Live Liquid Glass samples the monitor through Quickshell ScreencopyView. Wallpaper mode remains available for Refract.
Item {
    id: root

    required property Item target
    required property var screen
    property point windowOrigin: Qt.point(0, 0)
    property real radius: 8
    property real chamfer: 0
    property real strength: 0.72
    property bool liquid: false
    readonly property var captureScreen: screen && Quickshell.screens ? Quickshell.screens.find(s => s.name === screen.name) || null : null
    readonly property bool captureWanted: liquid && wanted && captureScreen !== null && !Theme.reducedMotion
    property var follow: null

    readonly property real lumaDamp: Math.max(0.28, 1.0 - Math.max(0, Theme.bgLuma - 0.45) * 0.9)
    readonly property real effStrength: Math.max(0, Math.min(1, strength)) * lumaDamp
    readonly property bool wanted: effStrength > 0.01 && target !== null && target.visible && target.opacity > 0.01 && visible && (!Window.window || Window.window.visible)
    readonly property size screenSize: Qt.size(screen ? screen.width : 1920, screen ? screen.height : 1080)
    readonly property string wallPath: wanted && WallpaperService.current ? ("file://" + WallpaperService.current) : ""

    Accessible.ignored: true

    Loader {
        id: captureLoader
        active: root.captureWanted
        sourceComponent: ScreencopyView {
            width: root.screenSize.width
            height: root.screenSize.height
            captureSource: root.captureScreen
            live: root.captureWanted
        }
    }
    ShaderEffectSource {
        id: capturedTexture
        sourceItem: captureLoader.item
        hideSource: true
        live: root.captureWanted
        visible: false
    }

    Image {
        id: wall
        visible: false
        width: root.screenSize.width
        height: root.screenSize.height
        source: root.wallPath
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.wanted && (root.captureWanted ? (captureLoader.item && captureLoader.item.hasContent) : wall.status === Image.Ready)
        fragmentShader: Qt.resolvedUrl("shaders/glass-refract.frag.qsb")
        readonly property variant src: root.captureWanted && captureLoader.item && captureLoader.item.hasContent ? capturedTexture : wall
        readonly property vector2d itemSize: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        readonly property vector2d itemPos: {
            void root.x; void root.y; void root.width; void root.height
            void root.target.x; void root.target.y; void root.target.width; void root.target.height
            void root.windowOrigin; void root.follow
            const p = root.mapToItem(null, 0, 0)
            const sx = root.screen ? Number(root.screen.x) || 0 : 0
            const sy = root.screen ? Number(root.screen.y) || 0 : 0
            return Qt.vector2d(root.windowOrigin.x - sx + p.x, root.windowOrigin.y - sy + p.y)
        }
        readonly property vector2d screenSize: Qt.vector2d(root.screenSize.width, root.screenSize.height)
        readonly property real radius: Math.max(0, root.radius)
        readonly property real chamfer: Math.max(0, root.chamfer)
        readonly property real liquid: root.liquid ? 1 : 0
        readonly property real rim: Math.min(root.liquid ? 14 : 9, Math.min(width, height) * 0.4)   // master-spec §2.3: a 6–10 px edge band
        readonly property real strength: root.effStrength
        readonly property real rimOnly: 0
    }
}
