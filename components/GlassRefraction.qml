import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "FileUrl.js" as FileUrl

// GlassRefraction — the edge of a glass surface, bending what is behind it (shaders/glass-refract.frag). Two sources:
//   liquid: false  the wallpaper's own picture, laid out as large as the screen; costs nothing while nothing moves
//   liquid: true   the live screen, one capture per window shared through LiveBackdrop; never falls back to the wallpaper
// strength is taken down over bright wallpapers, where bent light soon looks like dirt.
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

    // This window's share of the capture: taken while it is wanted, given back when the screen or the window changes.
    property string _heldScreen: ""
    property var _heldWin: null
    function _hold(name, win) {
        if (name === _heldScreen && (name === "" || win === _heldWin)) return
        if (_heldScreen !== "") {
            LiveBackdrop.reportTexture(_heldScreen, _heldWin, root, null, false)
            LiveBackdrop.release(_heldScreen, _heldWin, root)
        }
        _heldScreen = name
        _heldWin = name === "" ? null : win
        if (name !== "") LiveBackdrop.acquire(name, win, root)
    }
    function _syncHold() { _hold(captureWanted ? captureScreenName : "", hostWindow) }
    onCaptureWantedChanged: _syncHold()
    onCaptureScreenNameChanged: _syncHold()
    onHostWindowChanged: _syncHold()
    Component.onCompleted: _syncHold()
    Component.onDestruction: _hold("", null)

    readonly property bool isCaptureHost: captureWanted && LiveBackdrop.isHost(captureScreenName, hostWindow, root)
    readonly property var liveTexture: captureWanted ? LiveBackdrop.textureFor(captureScreenName, hostWindow) : null
    readonly property bool liveReady: captureWanted && liveTexture !== null

    readonly property real effStrength: Math.max(0, Math.min(1, strength)) * Math.max(0.28, 1 - 0.9 * Math.max(0, Theme.bgLuma - 0.45)) * (height > 0 && height <= 44 ? 0.65 : 1)
    readonly property bool wanted: visible && effStrength > 0.01 && Boolean(target) && target.visible && target.opacity > 0.01
        && (!Window.window || Window.window.visible)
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
        onItemChanged: {
            const screenName = root.captureScreenName
            const win = root.hostWindow
            const tex = item ? capturedTexture : null
            const ready = Boolean(item && item.hasContent)
            Qt.callLater(() => LiveBackdrop.reportTexture(screenName, win, root, tex, ready))
        }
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
        width: root.screenSize.width; height: root.screenSize.height
        source: root.wallPath
        sourceSize: Qt.size(width, height)
        fillMode: Image.PreserveAspectCrop   // as the wallpaper itself is shown, so the two line up
        asynchronous: true
        visible: false
    }

    // where this item lies on its screen; mapToItem can't be watched, so everything that moves the item is named here
    function _onScreen() {
        void [x, y, width, height, target.x, target.y, target.width, target.height, windowOrigin, follow]
        const p = mapToItem(null, 0, 0), s = screen || {}
        return Qt.vector2d(windowOrigin.x + p.x - (Number(s.x) || 0), windowOrigin.y + p.y - (Number(s.y) || 0))
    }
    ShaderEffect {
        anchors.fill: parent
        visible: root.wanted && (root.liquid ? root.liveReady : wall.status === Image.Ready)
        fragmentShader: Qt.resolvedUrl("shaders/glass-refract.frag.qsb")
        readonly property variant src: root.liquid && root.liveReady ? root.liveTexture : wall
        readonly property vector2d itemSize: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        readonly property vector2d itemPos: root._onScreen()
        readonly property vector2d screenSize: Qt.vector2d(root.screenSize.width, root.screenSize.height)
        readonly property real radius: Math.max(0, root.radius)
        readonly property real chamfer: Math.max(0, root.chamfer)
        readonly property real rim: Math.min(root.liquid ? 6 : 5, 0.22 * Math.min(width, height))   // keep compact bar pills crisp
        readonly property real strength: root.effStrength
        readonly property real live: root.liquid ? 1 : 0
    }
}
