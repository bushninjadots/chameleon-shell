pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// NotesMarginWindow — the Notes Margin's layer (Super+T): a slim column on the focused screen's right edge, under the top
// bar's reserve and above the bottom bar's, min(420, 24% of the screen) wide; the rest of the screen stays visible.
// Exclusive keyboard and a focus grab that closes it on an outside click (not in the first 250 ms: the opening click).
// NotesHost creates it only while Ui.notesMarginOpen, so every open starts fresh. The column slides in from the right.
PanelWindow {
    id: win
    property int keyFocus: WlrKeyboardFocus.Exclusive   // QA copies pass WlrKeyboardFocus.None
    property alias column: column
    property alias margin: margin
    readonly property double openedAt: Date.now()
    readonly property real inset: ShellState.bezelWidth + 8
    // a right side rail reserves its strip (SideRailBar's exclusiveZone: enabled, has modules or notches, zone on, not
    // fused into the frame); the Margin ignores exclusive zones, so it steps past that strip itself
    readonly property var rail: ShellState.bar("right")
    readonly property bool railReserves: rail.enabled !== false && rail.exclusiveZone !== false && ShellState.frameModeOf("right") !== "fused"
        && ((rail.top || []).length + (rail.center || []).length + (rail.bottom || []).length > 0 || (rail.shape === "notch" && (rail.notches || []).length > 0))
    readonly property real rightInset: Math.max(inset, railReserves ? ShellState.barExclusiveExtent("right", screen?.name ?? "") + 8 : 0)

    visible: Ui.notesMarginOpen
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; right: true }
    margins { top: ShellState.topBarReservedHeight + 8; bottom: ShellState.bottomBarReservedHeight + 8; right: win.rightInset }
    implicitWidth: Math.round(Math.min(420, (screen?.width ?? 1750) * 0.24))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-notes-margin"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.keyFocus

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible && win.keyFocus !== WlrKeyboardFocus.None
        onCleared: if (Date.now() - win.openedAt > 250) { Ui.notesMarginGrabClosedAt = Date.now(); Ui.notesMarginOpen = false }
    }

    // The column: NotesMargin fills it and owns the keys. openT eases it in: a short slide from the right edge and a fade
    // (none under reduced motion: Theme.animMs gives 0).
    Item {
        id: column
        property real openT: 0
        anchors.fill: parent
        opacity: column.openT
        transform: Translate { x: Math.round((1 - column.openT) * 48) }
        Behavior on openT { NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
        Component.onCompleted: column.openT = 1
        Accessible.role: Accessible.Dialog
        Accessible.name: qsTr("Notes margin")

        NotesMargin {
            id: margin
            anchors.fill: parent
            onDismissRequested: Ui.notesMarginOpen = false
        }
    }
}
