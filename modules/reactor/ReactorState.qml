pragma Singleton
import QtQuick
import Quickshell

// ReactorState — the Corner Reactor's pin (a click on the dial, or `qs ipc call chameleon reactor`), shared by the per-screen windows.
// The pin names the screen it was made on, so only that screen's dial unwinds ("" = every screen).
Singleton {
    id: root
    property bool pinned: false
    property string screenName: ""

    function toggle(name) {
        const n = String(name || "")
        if (root.pinned && (!n || !root.screenName || root.screenName === n)) { root.pinned = false; return }
        root.screenName = n
        root.pinned = true
    }
    function unpin() { root.pinned = false }
}
