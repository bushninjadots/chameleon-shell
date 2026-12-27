pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// LockModeSync — the standalone lock (lock/shell.qml) can't measure the wallpaper, so it can't resolve theme.mode
// "auto" itself. This writes the resolved answer (Theme.deskLight) to state/lock-mode.json, which the lock reads, along with
// the Sleeper's colours (sleeperTones, also used on the desktop) and how many notifications wait (the number only, never their text or sender).
// Started from shell.qml; writes only once the theme has settled and only when the answer changes.
Singleton {
    id: root
    readonly property bool light: Theme.deskLight
    readonly property int unread: NotificationService.unreadCount
    readonly property var ashTones: [Theme._prismPrimary, Theme._prismSecondary, Theme._prismTertiary]
    readonly property var sleeperTones: (ShellState.hud.sleeper || {}).themed === false ? [] : root.ashTones
    readonly property bool _ready: Theme.settled
    property string _written: ""
    function _write() {
        if (!root._ready) return
        const out = JSON.stringify({ light: root.light, unread: root.unread, sleeper: root.sleeperTones.map(String) }) + "\n"
        if (out === root._written) return
        root._written = out
        file.setText(out)
    }
    onLightChanged: debounce.restart()
    onUnreadChanged: debounce.restart()
    onSleeperTonesChanged: debounce.restart()      // after the colours' glide: each step starts the wait again
    on_ReadyChanged: debounce.restart()
    Timer { id: debounce; interval: 300; onTriggered: root._write() }
    FileView { id: file; path: ShellState.dir + "/lock-mode.json"; atomicWrites: true; printErrors: false }
}
