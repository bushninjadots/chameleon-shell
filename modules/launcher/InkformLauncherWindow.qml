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

    property var imprintScreen: null
    function beginImprint() {
        if (!visible || Theme.reducedMotion || Theme.animMs(180) <= 0) return
        stage.imprintSelection = { rows: launcher.results, index: launcher.currentIndex }
        imprintScreen = screen
        imprintTimer.restart()
    }
    function clearImprint() {
        imprintTimer.stop()
        imprintScreen = null
        stage.imprintSelection = null
    }
    Timer { id: imprintTimer; interval: Theme.animMs(180); onTriggered: win.clearImprint() }
    Connections {
        target: Ui
        function onLauncherOpenChanged() { if (Ui.launcherOpen) win.clearImprint() }
    }
    Connections { target: Theme; function onReducedMotionChanged() { if (Theme.reducedMotion) win.clearImprint() } }
    readonly property bool imprinting: !Ui.launcherOpen && !!imprintScreen
    visible: Ui.launcherOpen || imprinting
    screen: win.imprintScreen || win.launcher.screenNow
    mask: Ui.launcherOpen ? null : passThrough
    Region { id: passThrough }
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Ui.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onVisibleChanged: if (visible) openedAt = Date.now()

    HyprlandFocusGrab {
        windows: [win]
        active: Ui.launcherOpen
        onCleared: if (Ui.launcherOpen && Date.now() - win.openedAt > 250) Ui.launcherOpen = false
    }

    InkformStage {
        id: stage
        anchors.fill: parent
        launcher: win.launcher
        imprinting: win.imprinting
        onDismissRequested: Ui.launcherOpen = false
    }
}
