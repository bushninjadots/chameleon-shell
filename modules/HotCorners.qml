pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "../services/settings/Corners.js" as Corners

// HotCorners — push the pointer into a corner of the screen and something opens (layout.hotCorners, services/settings/Corners.js).
// Each corner that does something is a window of two by two dots. Not over a full-screen window, a game or Settings.
Scope {
    id: root
    signal overviewAsked()
    readonly property var cfg: (ShellState.layout || {}).hotCorners || ({})
    readonly property var used: Corners.used(cfg)
    readonly property bool on: used.length > 0 && !Ui.settingsOpen && !Ui.editMode && !Hypr.activeWindow?.fullscreen && !ContextProfile.suspendOverlays

    readonly property bool covered: Ui.exclusiveOverlays.some(k => Ui[k]) || Ui.musicOpen || Ui.notesOpen || Ui.notesSideOpen || Ui.workspaceOverviewOpen || Ui.settingsOpen
    property double closedAt: 0
    onCoveredChanged: if (!covered) closedAt = Date.now()
    property bool locked: false            // a corner locked the screen: the pointer still lies in it when you come back

    function run(what) {
        if (what === "overview") root.overviewAsked()
        else if (what === "launcher" || what === "clipboard") {
            const mode = what === "clipboard" ? "clip" : "apps", open = Ui.launcherOpen && Ui.launcherMode === mode
            Ui.launcherMode = mode; Ui.launcherOpen = !open
        }
        else if (what === "control") Ui.controlCentreAsked()
        else if (what === "notifications") Ui.notificationsOpen = !Ui.notificationsOpen
        else if (what === "music") Ui.musicOpen = !Ui.musicOpen
        else if (what === "notes") Ui.notesSideOpen = !Ui.notesSideOpen
        else if (what === "wallpaper") Ui.wallpaperOpen = !Ui.wallpaperOpen
        else if (what === "lock") { root.locked = true; SessionService.leave("lock") }
    }

    LazyLoader {
        active: root.on
        Variants {
            model: [].concat(...root.used.map(c => Quickshell.screens.map(s => ({ corner: c, screen: s }))))
            PanelWindow {
                id: win
                required property var modelData
                readonly property string corner: modelData.corner
                screen: modelData.screen
                anchors { top: corner[0] === "t"; bottom: corner[0] === "b"; left: corner[1] === "l"; right: corner[1] === "r" }
                implicitWidth: 2; implicitHeight: 2
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "chameleon-hot-corner"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    Accessible.ignored: true
                    onEntered: { const real = Corners.counts(Date.now() - root.closedAt, root.locked); root.locked = false; if (real) rest.restart() }
                    onExited: rest.stop()
                }
                Timer { id: rest; interval: Math.max(1, Corners.waitOf(root.cfg)); onTriggered: root.run(root.cfg[win.corner]) }
            }
        }
    }
}
