pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.inkline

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
    readonly property var dock: InklineState.dockFor(win.screen ? win.screen.name : "")
    readonly property string docked: Ui.launcherOpen && win.dock && win.screen ? win.screen.name : ""
    onDockedChanged: InklineState.searchOn = win.docked
    Component.onCompleted: InklineState.searchOn = win.docked
    Component.onDestruction: InklineState.searchOn = ""
    exclusiveZone: 0
    exclusionMode: win.dock ? ExclusionMode.Ignore : ExclusionMode.Normal   // docked, it measures from the screen's edge like the bar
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
        dock: win.dock
        imprinting: win.imprinting
        onDismissRequested: Ui.launcherOpen = false
    }
}
