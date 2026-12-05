import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.daybreak
import "../PenBar.js" as PenBar

// DaybreakInbox — window for the Faultline event rail (Ui.notificationsOpen, bell or
// Alt+N). Shown on the focused monitor only. It opens on the side of the pen bar's edge (PenBar.resolve): the left
// edge for a left bar, the right edge otherwise; the card hangs from the top, or rises from the bottom under a bottom
// bar. The window always respects exclusive zones, so the Faultline full-height rail never covers
// the bar. The mask follows the panel; a click anywhere else clears the focus grab and closes it, Escape closes it.
PanelWindow {
    id: win
    required property var modelData
    screen: win.modelData

    readonly property string barStyle: (ShellState.layout || {}).barStyle || ""
    readonly property string edge: ["cyber", "relay", "faultline"].indexOf(win.barStyle) >= 0
                                   ? PenBar.resolve(ShellState.layout, win.barStyle).edge : "top"
    readonly property bool leftSide: win.edge === "left"
    readonly property bool onThisScreen: {
        const m = Hyprland.focusedMonitor
        return !m || !win.modelData || m.name === win.modelData.name
    }
    readonly property bool open: Ui.notificationsOpen && win.onThisScreen
    property real t: win.open ? 1 : 0
    Behavior on t {
        NumberAnimation { duration: Theme.animMs(280); easing.type: Easing.OutCubic }
    }

    visible: win.open || win.t > 0.001
    anchors { top: true; bottom: true; left: win.leftSide; right: !win.leftSide }
    margins { top: 0; bottom: 0; left: 0; right: 0}
    implicitWidth: 520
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
        edge: win.edge
        open: win.open
        t: win.t
        focus: true
    }
}
