import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "FileUrl.js" as FileUrl

// GlassRefraction — SDF optical edge refraction (chameleon-vzd, adapted from liquid-glass Refraction.qml).
// Live Liquid Glass shares one bounded per-window ScreencopyView via LiveBackdrop (rim-only to avoid feedback).
// Wallpaper mode remains available for Refract; Liquid Glass never silently falls back to the wallpaper.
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
    readonly property string captureScreenName: captureScreen ? captureScreen.name : ""
    readonly property var hostWindow: Window.window || null
    readonly property bool captureWanted: liquid && wanted && captureScreen !== null && LiveBackdrop.allowed
    readonly property size captureSize: LiveBackdrop.captureSizeFor(screen)
    property var follow: null

    property string _heldScreen: ""
    property var _heldWin: null
    function _syncHold() {
        const want = captureWanted && captureScreenName !== ""
        if (want && _heldScreen === captureScreenName && _heldWin === hostWindow) return
        if (_heldScreen !== "") {
            LiveBackdrop.reportTexture(_heldScreen, _heldWin, root, null, false)
            LiveBackdrop.release(_heldScreen, _heldWin, root)
            _heldScreen = ""
            _heldWin = null
        }
        if (want) {
            _heldScreen = captureScreenName
            _heldWin = hostWindow
            LiveBackdrop.acquire(_heldScreen, _heldWin, root)
        }
    }
    onCaptureWantedChanged: _syncHold()
    onCaptureScreenNameChanged: _syncHold()
    onHostWindowChanged: _syncHold()
    Component.onCompleted: _syncHold()
    Component.onDestruction: {
        if (_heldScreen !== "") {
            LiveBackdrop.reportTexture(_heldScreen, _heldWin, root, null, false)
            LiveBackdrop.release(_heldScreen, _heldWin, root)
            _heldScreen = ""
            _heldWin = null
        }
    }

    readonly property bool isCaptureHost: captureWanted && LiveBackdrop.isHost(captureScreenName, hostWindow, root)
    readonly property var liveTexture: captureWanted ? LiveBackdrop.textureFor(captureScreenName, hostWindow) : null
    readonly property bool liveReady: captureWanted && liveTexture !== null

    readonly property real lumaDamp: Math.max(0.28, 1.0 - Math.max(0, Theme.bgLuma - 0.45) * 0.9)
    readonly property real effStrength: Math.max(0, Math.min(1, strength)) * lumaDamp
    readonly property bool wanted: effStrength > 0.01 && target !== null && target.visible && target.opacity > 0.01 && visible && (!Window.window || Window.window.visible)
    readonly property size screenSize: Qt.size(screen ? screen.width : 1920, screen ? screen.height : 1080)
    readonly property string wallPath: wanted && !liquid && WallpaperService.current ? FileUrl.of(WallpaperService.current) : ""

    Accessible.ignored: true

    Loader {
        id: captureLoader
        active: root.isCaptureHost
        sourceComponent: ScreencopyView {
            width: root.captureSize.width
            height: root.captureSize.height
            captureSource: root.captureScreen
            live: root.isCaptureHost
        }
        onItemChanged: LiveBackdrop.reportTexture(root.captureScreenName, root.hostWindow, root, item ? capturedTexture : null, Boolean(item && item.hasContent))
    }
    Connections {
        target: captureLoader.item
        enabled: root.isCaptureHost && captureLoader.item !== null
        function onHasContentChanged() {
            LiveBackdrop.reportTexture(root.captureScreenName, root.hostWindow, root, capturedTexture, Boolean(captureLoader.item && captureLoader.item.hasContent))
        }
    }
    ShaderEffectSource {
        id: capturedTexture
        sourceItem: captureLoader.item
        hideSource: true
        live: root.isCaptureHost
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
        visible: root.wanted && (root.liquid ? root.liveReady : wall.status === Image.Ready)
        fragmentShader: Qt.resolvedUrl("shaders/glass-refract.frag.qsb")
        readonly property variant src: root.liquid ? (root.liveReady ? root.liveTexture : wall) : wall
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
        readonly property real rim: Math.min(root.liquid ? 16 : 9, Math.min(width, height) * 0.4)   // wider curved meniscus for liquid glass
        readonly property real strength: root.effStrength
        readonly property real rimOnly: root.liquid ? 1 : 0
    }
}
