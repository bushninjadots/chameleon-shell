pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.wallpaper

// InkplateWindow — lazy overlay host for Inkplate Wallpaper Darkroom using Hyprland layer blur.
PanelWindow {
    id: root
    required property bool opened

    visible: root.opened
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors { top: true; left: true; right: true; bottom: true }
    margins.bottom: ShellState.bottomBarReservedHeight + 4
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-wallpaper"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    onVisibleChanged: if (visible && stageLoader.item) Qt.callLater(() => stageLoader.item.forceActiveFocus())

    Loader {
        id: stageLoader
        anchors.fill: parent
        focus: true
        active: root.opened
        onLoaded: if (item) Qt.callLater(() => item.forceActiveFocus())
        sourceComponent: InkplateStage {
            anchors.fill: parent
            onDismissRequested: Ui.wallpaperOpen = false
        }
    }
}
