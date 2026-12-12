pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// NotesWindow — the overlay layer hosting NotesStage (InkformLauncherWindow's pattern): full screen on the focused
// monitor, exclusive keyboard, a focus grab that closes it on an outside click. NotesHost creates it only while
// Ui.notesOpen, so every open starts fresh (field focused, Ui.noteDraft taken over).
PanelWindow {
    id: win
    property int keyFocus: WlrKeyboardFocus.Exclusive   // QA copies pass WlrKeyboardFocus.None
    property alias stage: stage
    readonly property double openedAt: Date.now()

    visible: Ui.notesOpen
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-notes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.keyFocus

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible && win.keyFocus !== WlrKeyboardFocus.None
        onCleared: if (Date.now() - win.openedAt > 250) Ui.notesOpen = false
    }

    NotesStage {
        id: stage
        anchors.fill: parent
        onDismissRequested: Ui.notesOpen = false
    }
}
