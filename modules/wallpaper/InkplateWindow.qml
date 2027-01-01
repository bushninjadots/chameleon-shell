pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.wallpaper

// InkplateWindow — lazy overlay host for Inkplate Wallpaper Darkroom using Hyprland layer blur.
// The stage is built once in the background after startup and kept loaded while closed (with active: false),
// so opening the picker does not pay component-construction or image-decode latency again.
PanelWindow {
    id: root
    required property bool opened
    property bool warm: false
    property var preloadUrls: []

    visible: root.opened && !(stageLoader.item && stageLoader.item.importing)      // this overlay would cover the file chooser and hold its keys
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onVisibleChanged: if (visible && stageLoader.item) Qt.callLater(() => stageLoader.item.forceActiveFocus())

    function refreshPreload() {
        if (!root.warm) return
        const files = WallpaperService.files || []
        if (!files.length) { root.preloadUrls = []; return }
        let idx = files.indexOf(WallpaperService.current)
        if (idx < 0) idx = 0
        const out = []
        for (let d = -24; d <= 24; d++) {
            const p = files[(idx + d + files.length) % files.length]
            const u = p ? WallpaperService.thumbFor(p) : ""
            if (u) out.push(u)
        }
        root.preloadUrls = out
    }
    Connections {
        target: WallpaperService
        function onCurrentChanged() { root.refreshPreload() }
        function onFilesChanged() { root.refreshPreload() }
    }
    Timer { interval: 1500; running: true; onTriggered: { root.warm = true; root.refreshPreload() } }

    Loader {
        id: stageLoader
        anchors.fill: parent
        focus: true
        active: root.opened || root.warm
        onLoaded: if (item && root.opened) Qt.callLater(() => item.forceActiveFocus())
        sourceComponent: InkplateStage {
            floor: ShellState.bottomBarReservedHeight + 4      // the dimming goes under the bottom bar, what you use stays above it
            active: root.opened
            onDismissRequested: Ui.wallpaperOpen = false
        }
    }

    // Hidden decode queue: warms QQuickPixmap's cache for the current wallpaper and its neighbours while idle.
    Item {
        visible: false
        Repeater {
            model: root.preloadUrls
            Image {
                required property string modelData
                source: modelData
                asynchronous: true
                cache: true
                sourceSize: Qt.size(0, 0)
            }
        }
    }
}
