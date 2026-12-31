import QtQuick
import Quickshell
import Quickshell.Io

// ZenDesk — the start page of the Zen browser (integrations/zen) asks the shell for what it already knows, instead of
// measuring the computer a second time: `qs ipc call zendesk state <song> <list>` and `… act <name> <value>`.
// Everything behind it (essentials/ZenDeskState.qml) is alive only while the page keeps asking.
Scope {
    id: root
    property bool asked: false
    Timer { id: lease; interval: 12000; onTriggered: root.asked = false }
    function _keep() { root.asked = true; lease.restart() }

    LazyLoader { id: desk; active: root.asked; source: Qt.resolvedUrl("essentials/ZenDeskState.qml") }

    IpcHandler {
        target: "zendesk"
        // song: the `song` of the lyrics the page already has (they are left out then), or "-"; list: "1" adds the programs
        function state(song: string, list: string): string { root._keep(); return desk.item ? JSON.stringify(desk.item.read(song, list === "1")) : "{}" }
        // value is percent-encoded: qs ipc splits arguments on commas
        function act(name: string, value: string): string {
            root._keep()
            let v = ""
            try { v = decodeURIComponent(value) } catch (e) { return "ERR: unreadable value" }
            return desk.item ? desk.item.act(name, v) || "OK" : "ERR: not ready"
        }
    }
}
