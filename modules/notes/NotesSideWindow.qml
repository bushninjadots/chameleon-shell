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
    // a side rail that reserves its strip (enabled, has modules or notches, zone on, not fused into the frame)
    function railInset(id) {
        const r = ShellState.bar(id)
        const has = (r.top || []).length + (r.center || []).length + (r.bottom || []).length > 0 || (r.shape === "notch" && (r.notches || []).length > 0)
        return r.enabled !== false && r.exclusiveZone !== false && ShellState.frameModeOf(id) !== "fused" && has
            ? ShellState.barExclusiveExtent(id, win.screen?.name ?? "") : 0
    }
    readonly property bool bezel: ShellState.bezelWidth > 0
    readonly property real leftInset: Math.max(ShellState.bezelWidth, railInset("left")) + 8
    readonly property real rightInset: Math.max(ShellState.bezelWidth, railInset("right")) + 8
    readonly property real topInset: ShellState.topBarReservedHeight + (bezel ? ShellState.bezelRimTop : 0) + 8
    readonly property real bottomInset: ShellState.bottomBarReservedHeight + (bezel ? ShellState.bezelRimBottom : 0) + 8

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
        screenRect: ({ x: win.leftInset, y: 0, w: Math.max(0, win.width - win.leftInset - win.rightInset),
                       h: Math.max(0, win.height - win.bottomInset), top: win.topInset })
        originX: win.mon?.x ?? 0
        originY: win.mon?.y ?? 0
        monitorId: win.mon?.id ?? -1
        onDismissRequested: Ui.notesSideOpen = false
        onClosed: Qt.callLater(() => { if (!Ui.notesSideOpen) Ui.notesSideAlive = false })

        NotesSide {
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
