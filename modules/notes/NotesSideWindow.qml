pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// NotesSideWindow — the Notes Side's layer (Super+T): full-screen on the focused screen, but input only on the panel
// (mask), so the rest of the screen stays live. NotesSideFrame places the panel beside the focused window and draws the
// ink. Exclusive keyboard and a focus grab that closes it on an outside click (not in the first 250 ms: the opening
// click). NotesHost keeps it loaded while Ui.notesSideOpen or Ui.notesSideAlive (the withdraw animation after a close);
// keyboard, grab and mask drop the moment it closes.
PanelWindow {
    id: win
    property int keyFocus: WlrKeyboardFocus.Exclusive   // QA copies pass WlrKeyboardFocus.None
    property alias frame: frame
    property double openedAt: Date.now()
    readonly property var mon: screen ? Hyprland.monitorFor(screen) : null
    NotesInsets { id: insets; screen: win.screen }

    // locked at creation to the focused monitor (the focused window's): it never follows focus to another screen
    property string screenName: ""
    screen: Quickshell.screens.find(s => s.name === (win.screenName || Hyprland.focusedMonitor?.name)) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: Ui.notesSideOpen && frame.ready ? frame.panel : null }
    WlrLayershell.namespace: "chameleon-notes-side"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Ui.notesSideOpen ? win.keyFocus : WlrKeyboardFocus.None

    property bool grabOn: true   // dropped for one turn to re-arm a grab cleared in the first 250 ms
    HyprlandFocusGrab {
        windows: [win]
        active: Ui.notesSideOpen && win.keyFocus !== WlrKeyboardFocus.None && win.grabOn
        onCleared: {
            if (Date.now() - win.openedAt > 250) { Ui.notesSideGrabClosedAt = Date.now(); Ui.notesSideOpen = false }
            else if (Ui.notesSideOpen) { win.grabOn = false; Qt.callLater(() => win.grabOn = true) }   // the opening click: grab again
        }
    }
    Connections {
        target: Ui
        // reopened while it withdraws: start fresh on the focused screen (the frame picks the focused window again)
        function onNotesSideOpenChanged() { if (Ui.notesSideOpen) { win.openedAt = Date.now(); win.screenName = Hyprland.focusedMonitor?.name ?? win.screenName } }
    }
    Component.onCompleted: { win.screenName = win.screen?.name ?? ""; Ui.notesSideAlive = true }
    Component.onDestruction: Ui.notesSideAlive = false

    NotesSideFrame {
        id: frame
        anchors.fill: parent
        focus: true
        open: Ui.notesSideOpen
        screenRect: ({ x: insets.left, y: 0, w: Math.max(0, win.width - insets.left - insets.right),
                       h: Math.max(0, win.height - insets.bottom), top: insets.top })
        originX: win.mon?.x ?? 0
        originY: win.mon?.y ?? 0
        monitorId: win.mon?.id ?? -1
        onDismissRequested: Ui.notesSideOpen = false
        onExpandRequested: side.expand()
        onClosed: Qt.callLater(() => { if (!Ui.notesSideOpen) Ui.notesSideAlive = false })

        NotesSide {
            id: side
            anchors.fill: parent
            focus: true
            ink: frame.grains
            targetWin: frame.targetWin
            today: frame.todayKey
            open: Ui.notesSideOpen
            onDismissRequested: Ui.notesSideOpen = false
        }
    }
}
