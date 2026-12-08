pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// InkformLauncherWindow — Wayland overlay LayerShell host for InkformStage.
PanelWindow {
    id: win
    required property var launcher
    property alias searchField: stage.searchField
    property alias resultList: stage.resultList
    property double openedAt: 0

    visible: Ui.launcherOpen
    screen: win.launcher.screenNow
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: if (visible) openedAt = Date.now()

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: if (Date.now() - win.openedAt > 250) Ui.launcherOpen = false
    }

    InkformStage {
        id: stage
        anchors.fill: parent
        launcher: win.launcher
        onDismissRequested: Ui.launcherOpen = false
    }
}
