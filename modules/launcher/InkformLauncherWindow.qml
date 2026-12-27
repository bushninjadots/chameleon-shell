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
        leave.launch()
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
    // a layer keeps the name it was opened with, so DIM / CLEAR takes it down for a moment and puts it back
    property bool renaming: false
    readonly property bool clear: stage.clear
    property bool named: false              // the name follows clear only while the layer is down: changing it on a live one crashes
    property bool built: false              // each opening builds this window anew: clear settling then is no toggle
    onClearChanged: if (built && visible) rename.restart(); else named = clear
    // not in the click itself: the window must not go away under its own event
    Timer { id: rename; interval: 1; onTriggered: { win.renaming = true; win.named = win.clear; back.restart() } }
    Timer { id: back; interval: 20; onTriggered: win.renaming = false }
    visible: (Ui.launcherOpen || imprinting || leave.on) && !renaming
    readonly property alias leaving: leave.on     // keeps this window loaded (Launcher.qml)
    screen: win.imprintScreen || leave.frozen || win.launcher.screenNow
    mask: Ui.launcherOpen ? null : passThrough
    Region { id: passThrough }
    anchors { top: true; bottom: true; left: true; right: true }
    readonly property var dock: InklineState.dockFor(win.screen ? win.screen.name : "")
    readonly property string docked: Ui.launcherOpen && win.dock && win.screen ? win.screen.name : ""
    onDockedChanged: InklineState.searchOn = win.docked
    Component.onCompleted: { win.used = Hypr.activeWindow; win.named = win.clear; win.built = true; InklineState.searchOn = win.docked }
    Component.onDestruction: InklineState.searchOn = ""
    exclusiveZone: 0
    exclusionMode: win.dock ? ExclusionMode.Ignore : ExclusionMode.Normal   // docked, it measures from the screen's edge like the bar
    color: "transparent"
    // Hyprland blurs and glazes chameleon-launcher behind everything that is not fully see-through, which draws a box around
    // every line of ink. The clear launcher has a name of its own, which no blur rule matches.
    WlrLayershell.namespace: win.named ? "chameleon-launcher-clear" : "chameleon-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Ui.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onVisibleChanged: if (visible) openedAt = Date.now()

    HyprlandFocusGrab {
        windows: [win]
        active: Ui.launcherOpen && !win.renaming
        onCleared: if (Ui.launcherOpen && !win.renaming && Date.now() - win.openedAt > 250) Ui.launcherOpen = false
    }

    InkformLeave { id: leave; open: Ui.launcherOpen; able: stage.pulling; screen: win.screen; origin: stage.captureOrigin }
    // the window in use as the launcher opens: words are taken from there first
    property var used: null
    InkformStage {
        id: stage
        leave: leave; nearby: leave.placeOf(win.used) ?? Qt.rect(0, 0, 0, 0)
        anchors.fill: parent
        launcher: win.launcher
        dock: win.dock
        imprinting: win.imprinting
        captureScreen: win.screen
        // the bars' strips lie outside this window: Hyprland says how wide they are at the left and the top
        captureOrigin: {
            const s = win.screen, r = Hyprland.monitorFor(s)?.lastIpcObject?.reserved || []
            const start = (gap, near, far) => gap <= 0 ? 0 : Math.abs((near ?? 0) + (far ?? 0) - gap) < 2 ? near : gap   // unknown: a bar at the top or left
            return s ? Qt.point(start(s.width - win.width, r[0], r[2]), start(s.height - win.height, r[1], r[3])) : Qt.point(0, 0)
        }
        overWindows: (Hyprland.monitorFor(win.screen)?.activeWorkspace?.toplevels.values.length ?? 0) > 0
        onDismissRequested: Ui.launcherOpen = false
    }
}
