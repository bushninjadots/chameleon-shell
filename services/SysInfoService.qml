pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "sysinfo/SysInfoParse.js" as Parse

// SysInfoService — fastfetch facts for the Bento profile banner (tools/sysinfo.sh). Runs fastfetch when the first
// user arrives (each Bento open) and on refresh(); UPTIME is derived from the boot time, so nothing polls.
Singleton {
    id: root
    property int users: 0
    readonly property bool wanted: users > 0
    property var rows: []
    property string logo: ""
    property real bootMs: 0
    property bool loaded: false
    property string error: ""          // "" | "missing" | "failed"
    readonly property bool busy: jsonProc.running

    onWantedChanged: if (wanted) refresh()

    function refresh() {
        if (jsonProc.running) return
        jsonProc.running = true
        if (!logo && !logoProc.running) logoProc.running = true
    }

    Process {
        id: jsonProc
        command: [Quickshell.shellDir + "/tools/sysinfo.sh", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = Parse.parse(text, Quickshell.env("SHELL") || "")
                if (!r.ok) return
                root.rows = r.rows
                root.bootMs = r.bootMs
                root.loaded = true
                root.error = ""
            }
        }
        onExited: code => { if (code === 3) root.error = "missing"; else if (code !== 0 || !root.loaded) root.error = root.loaded ? "" : "failed" }
    }
    Process {
        id: logoProc
        command: [Quickshell.shellDir + "/tools/sysinfo.sh", "logo"]
        stdout: StdioCollector { onStreamFinished: root.logo = Parse.logo(text) }
    }
}
