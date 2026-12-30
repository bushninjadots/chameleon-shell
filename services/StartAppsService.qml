pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// StartAppsService — the apps that start with the computer (layout.startApps, desktop entry ids). The shell opens them once
// after you log in, a moment apart; a restart of the shell in the same session does not open them again.
Singleton {
    id: root
    readonly property int most: 20
    readonly property var ids: { const l = (ShellState.layout || {}).startApps; return Array.isArray(l) ? l : [] }
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""
    property var queue: []

    function has(id) { return ids.indexOf(id) >= 0 }
    function add(id) { if (id && !has(id) && ids.length < most) ShellState.set("layout", "startApps", ids.concat([id])) }
    function remove(id) { ShellState.set("layout", "startApps", ids.filter(x => x !== id)) }

    function begin() { }                   // EssentialsHost: builds this one at the start
    readonly property bool ready: ShellState.allDomainsReady && !ShellState.safeMode && session !== ""
    onReadyChanged: if (ready) login.restart()
    Component.onCompleted: if (ready) login.restart()
    Timer {
        id: login
        interval: 5000                     // the bar, the network and the tray come first
        onTriggered: {
            if (mark.text().trim() === root.session) return
            mark.setText(root.session + "\n")
            root.queue = root.ids.slice(0, root.most)
        }
    }
    Timer {
        interval: 700; repeat: true; triggeredOnStart: true
        running: root.queue.length > 0
        onTriggered: { const id = root.queue[0]; root.queue = root.queue.slice(1); if (AppCatalog.entryFor(id)) AppCatalog.launch(id) }
    }
    FileView {
        id: mark
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/chameleon-start-apps"
        blockLoading: true; printErrors: false; atomicWrites: true
    }
}
