import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.daybreak
import "../PenBar.js" as PenBar

// DaybreakInbox — window for the Daybreak notification drawer / Faultline event rail (Ui.notificationsOpen, bell or
// Alt+N). Shown on the focused monitor only. It opens on the side of the pen bar's edge (PenBar.resolve): the left
// edge for a left bar, the right edge otherwise; the card hangs from the top, or rises from the bottom under a bottom
// bar. The window always respects exclusive zones, so neither the card nor the Faultline full-height rail ever covers
// the bar. The mask follows the panel; a click anywhere else clears the focus grab and closes it, Escape closes it.
PanelWindow {
    id: win
    required property var modelData
    screen: win.modelData

    readonly property bool rail: (ShellState.layout || {}).skin === "faultline"
    readonly property string barStyle: (ShellState.layout || {}).barStyle || ""
    readonly property string edge: ["cyber", "relay", "daybreak", "faultline"].indexOf(win.barStyle) >= 0
                                   ? PenBar.resolve(ShellState.layout, win.barStyle).edge : "top"
    readonly property bool leftSide: win.edge === "left"
    readonly property bool onThisScreen: {
        const m = Hyprland.focusedMonitor
        return !m || !win.modelData || m.name === win.modelData.name
    }
    readonly property bool open: Ui.notificationsOpen && win.onThisScreen
    property real t: win.open ? 1 : 0
    Behavior on t {
        NumberAnimation { duration: Theme.animMs(win.rail ? 280 : 200); easing.type: Easing.OutCubic }
    }

    visible: win.open || win.t > 0.001
    anchors { top: true; bottom: true; left: win.leftSide; right: !win.leftSide }
    margins { top: win.rail ? 0 : 8; bottom: win.rail ? 0 : 8; left: win.rail ? 0 : 8; right: win.rail ? 0 : 8 }
    implicitWidth: win.rail ? 520 : 410
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-daybreak-inbox"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { item: content.panelHit }

    HyprlandFocusGrab {
        windows: [win]
        active: win.open
        onCleared: DaybreakState.closeInbox()
    }

    DaybreakInboxContent {
        id: content
        anchors.fill: parent
        rail: win.rail
        edge: win.edge
        open: win.open
        t: win.t
        focus: true
    }
}
