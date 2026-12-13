pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// NotesCaptureWindow — the quick capture's layer: full-screen on the anchor's (else the focused) screen, but input only
// on the box (mask), so the rest of the screen stays live (NotesSideWindow's pattern). NotesCapture places the box beside
// the focused window and does the work. Exclusive keyboard and a focus grab that closes it on an outside click (not in
// the first 250 ms: the opening click). NotesHost builds it once, idle, a few seconds after the shell starts (Ui.noteCaptureWarm)
// and keeps it: while closed the window is unmapped (visible: mapped) and nothing in it runs, so the first Super+Shift+T
// only maps and unfolds it. mapped is true from an open until the fold after the close has finished; keyboard, grab and
// mask drop the moment it closes.
PanelWindow {
    id: win
    property int keyFocus: WlrKeyboardFocus.Exclusive   // QA copies pass WlrKeyboardFocus.None
    property alias capture: capture
    property double openedAt: Date.now()
    property bool mapped: false                          // open, or still folding back into its edge line
    readonly property var mon: screen ? Hyprland.monitorFor(screen) : null
    NotesInsets { id: insets; screen: win.screen }

    // locked at creation (and each reopen): the module's screen, else the focused one
    property string screenName: ""
    function pickScreen() { return Ui.noteCaptureAnchor?.bar?.screen?.name || Hyprland.focusedMonitor?.name || "" }
    visible: win.mapped
    screen: Quickshell.screens.find(s => s.name === win.screenName) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: Ui.noteCaptureOpen && capture.frame.ready ? capture.frame.panel : null }
    WlrLayershell.namespace: "chameleon-notes-capture"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Ui.noteCaptureOpen ? win.keyFocus : WlrKeyboardFocus.None

    property bool grabOn: true   // dropped for one turn to re-arm a grab cleared in the first 250 ms
    HyprlandFocusGrab {
        windows: [win]
        active: Ui.noteCaptureOpen && win.keyFocus !== WlrKeyboardFocus.None && win.grabOn
        onCleared: {
            if (Date.now() - win.openedAt > 250) { Ui.noteCaptureGrabClosedAt = Date.now(); Ui.noteCaptureOpen = false }   // the module's own click lands here first
            else if (Ui.noteCaptureOpen) { win.grabOn = false; Qt.callLater(() => win.grabOn = true) }   // the opening click: grab again
        }
    }
    Connections {
        target: Ui
        function onNoteCaptureOpenChanged() { if (Ui.noteCaptureOpen) win.show() }
    }
    function show() {   // the screen first, then the map: the surface is not made on the old screen and moved
        win.openedAt = Date.now()
        win.screenName = win.pickScreen()
        win.mapped = true
        Ui.noteCaptureAlive = true
    }
    Component.onCompleted: { Ui.noteCaptureBuilds++; if (Ui.noteCaptureOpen) win.show() }   // built idle (warm): stays unmapped
    Component.onDestruction: Ui.noteCaptureAlive = false

    NotesCapture {
        id: capture
        anchors.fill: parent
        screenRect: ({ x: insets.left, y: 0, w: Math.max(0, win.width - insets.left - insets.right),
                       h: Math.max(0, win.height - insets.bottom), top: insets.top })
        originX: win.mon?.x ?? 0
        originY: win.mon?.y ?? 0
        monitorId: win.mon?.id ?? -1
        onFolded: Qt.callLater(() => { if (!Ui.noteCaptureOpen) { win.mapped = false; Ui.noteCaptureAlive = false } })
    }
}
