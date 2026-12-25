pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// SessionService — snapshots and restores Hyprland workspace sessions via tools/session-manager.py.
// Demand-driven only: runs only when invoked from SetupsPanel, CommandPalette, or IPC.
Singleton {
    id: root
    readonly property string script: Quickshell.shellDir + "/tools/session-manager.py"
    property var sessions: []
    property bool busy: listProc.running || actProc.running
    property string status: ""
    property bool statusFault: false

    // the power menu and the bar's power page: "lock" | "suspend" | "logout" | "reboot" | "shutdown"
    function leave(id) {
        if (id === "lock") Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh", "--pour"])
        else if (id === "suspend") Quickshell.execDetached(["systemctl", "suspend"])
        else if (id === "logout") Hyprland.dispatch(Hypr.lua ? "hl.dsp.exit()" : "exit")
        else if (id === "reboot") Quickshell.execDetached(["systemctl", "reboot"])
        else if (id === "shutdown") Quickshell.execDetached(["systemctl", "poweroff"])
    }

    function refresh() {
        if (!listProc.running) listProc.running = true
    }

    function saveCurrent(name, profile) {
        if (actProc.running) return
        const n = String(name || "").trim() || ("Session " + Qt.formatDateTime(new Date(), "d MMM HH:mm"))   // the day too: a name used twice replaces the older one
        actProc.mode = "save"
        actProc.command = ["python3", root.script, "save", n, String(profile || "")]
        actProc.running = true
    }

    function restore(id) {
        if (actProc.running || !id) return
        actProc.mode = "restore"
        actProc.command = ["python3", root.script, "restore", String(id)]
        actProc.running = true
    }

    function remove(id) {
        if (actProc.running || !id) return
        actProc.mode = "delete"
        actProc.command = ["python3", root.script, "delete", String(id)]
        actProc.running = true
    }

    Process {
        id: listProc
        command: ["python3", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(text)
                    if (Array.isArray(arr)) root.sessions = arr
                } catch (e) {}
            }
        }
    }

    Process {
        id: actProc
        property string mode: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text)
                    root.statusFault = !r.ok
                    if (!r.ok) { root.status = "[!] " + (r.error || "Session action failed"); return }
                    if (actProc.mode === "save") {
                        root.status = qsTr("Saved %1").arg(r.session ? r.session.name : "")
                        root.refresh()
                    } else if (actProc.mode === "restore") {
                        const cnt = (r.launched || []).length
                        root.status = qsTr("Restored (%1 launched, %2 skipped)").arg(cnt).arg((r.skipped || []).length)
                        if (r.profile && ContextProfile.choices.includes(r.profile))
                            ShellState.set("layout", "contextProfile", r.profile)
                    } else if (actProc.mode === "delete") {
                        root.status = qsTr("Session removed")
                        root.refresh()
                    }
                } catch (e) { root.statusFault = true; root.status = "[!] Bad response" }
            }
        }
    }

    IpcHandler {
        target: "sessions"
        function list(): string { return JSON.stringify(root.sessions) }
        function save(name: string): void { root.saveCurrent(name, ContextProfile.current) }
        function restore(id: string): void { root.restore(id) }
    }
}
