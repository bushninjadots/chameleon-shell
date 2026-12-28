pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import "../state/LayoutNames.js" as LayoutNames

QtObject {
    id: request

    property bool lua: false
    readonly property bool applying: requested.length > 0
    property string feedback: ""
    property string requested: ""
    signal accepted(string layout)

    function apply(layout: string): void {
        if (applying || write.running || verify.running || !LayoutNames.valid(layout)) return
        requested = layout
        feedback = "Applying " + layout + "…"
        write.running = true
        deadline.restart()
    }

    function finish(confirmed: bool, detail: string): void {
        if (!applying) return
        const layout = requested
        requested = ""
        deadline.stop()
        feedback = confirmed ? "Applied " + layout : "Could not confirm " + layout + " in Hyprland"
        if (!confirmed && detail) feedback += " · " + detail.trim().split("\n")[0].slice(0, 140)
        if (confirmed) accepted(layout)
    }

    property Timer deadline: Timer {
        interval: 4000
        onTriggered: {
            request.finish(false, "Timed out")
            write.running = false
            verify.running = false
        }
    }

    property Process write: Process {
        command: request.lua
            ? ["hyprctl", "eval", "hl.config({ general = { layout = " + JSON.stringify(request.requested) + " } })"]
            : ["hyprctl", "keyword", "general:layout", request.requested]
        stderr: StdioCollector { id: writeError }
        onExited: code => {
            if (!request.applying) return
            if (code === 0) verify.running = true
            else request.finish(false, writeError.text)
        }
    }

    property Process verify: Process {
        command: ["hyprctl", "-j", "getoption", "general:layout"]
        stdout: StdioCollector {
            id: actual
        }
        onExited: code => {
            if (!request.applying) return
            let layout = ""
            try { layout = JSON.parse(actual.text).str } catch (e) {}
            request.finish(code === 0 && layout === request.requested, layout ? "Compositor reports " + layout : "")
        }
    }
}
