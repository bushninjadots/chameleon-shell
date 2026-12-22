pragma Singleton
import QtQuick
import Quickshell
import qs.services

// ReactorState — the Corner Reactor's pin (a click on the dial, or `qs ipc call chameleon reactor`), shared by the per-screen windows.
// The pin names the screen it was made on, so only that screen's dial unwinds ("" = every screen).
Singleton {
    id: root
    property bool pinned: false
    property string screenName: ""
    // the dial's text: read from across the desk, so a step up from the bars' sizes (titles use textTitle)
    readonly property int textSub: Math.round(Theme.sizeLg * 1.08)
    readonly property int textMain: Math.round(Theme.sizeLg * 1.17)
    readonly property int textTitle: Math.round(Theme.sizeXl * 1.11)

    function toggle(name) {
        const n = String(name || "")
        if (root.pinned && (!n || !root.screenName || root.screenName === n)) { root.pinned = false; return }
        root.screenName = n
        root.pinned = true
    }
    function unpin() { root.pinned = false }
}
