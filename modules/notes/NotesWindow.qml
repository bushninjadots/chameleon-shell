pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// NotesWindow — the layer of the notes page: the whole focused screen, but only the page itself takes the pointer (mask), so the
// rest stays live. Exclusive keyboard, and a focus grab that closes the page on a click outside (not in the first 250 ms: the
// opening click). NotesHost keeps it until the page's last ink has settled (Ui.notesAlive).
PanelWindow {
    id: win
    property int keyFocus: WlrKeyboardFocus.Exclusive   // QA copies pass WlrKeyboardFocus.None
    property alias page: page
    readonly property bool open: Ui.notesOpen || Ui.notesSideOpen
    property double openedAt: Date.now()
    readonly property var mon: screen ? Hyprland.monitorFor(screen) : null
    property string screenName: Hyprland.focusedMonitor?.name ?? ""
    NotesInsets { id: insets; screen: win.screen }

    screen: Quickshell.screens.find(s => s.name === win.screenName) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: win.open ? page.panel : null }
    WlrLayershell.namespace: "chameleon-notes-side"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.open ? win.keyFocus : WlrKeyboardFocus.None

    property bool grabOn: true   // dropped for one turn to re-arm a grab cleared in the first 250 ms
    HyprlandFocusGrab {
        windows: [win]
        active: win.open && win.keyFocus !== WlrKeyboardFocus.None && win.grabOn
        onCleared: {
            if (Date.now() - win.openedAt > 250) { Ui.notesSideGrabClosedAt = Date.now(); page.close() }
            else if (win.open) { win.grabOn = false; Qt.callLater(() => win.grabOn = true) }
        }
    }
    onOpenChanged: if (win.open) { win.openedAt = Date.now(); win.screenName = Hyprland.focusedMonitor?.name ?? win.screenName }
    Component.onCompleted: { win.screenName = win.screenName; Ui.notesAlive = true }      // the screen it opened on, not the focused one later
    Component.onDestruction: Ui.notesAlive = false

    NotesPage {
        id: page
        anchors.fill: parent
        focus: true
        screenRect: ({ x: insets.left, y: 0, w: Math.max(0, win.width - insets.left - insets.right),
                       h: Math.max(0, win.height - insets.bottom), top: insets.top })
        track.originX: win.mon?.x ?? 0
        track.originY: win.mon?.y ?? 0
        track.monitorId: win.mon?.id ?? -1
        pen.screen: win.screen
        onGone: Qt.callLater(() => { if (!win.open) Ui.notesAlive = false })
    }
}
