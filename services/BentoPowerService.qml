pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: power
    property string current: ""
    property var profiles: []
    property string error: ""
    readonly property bool busy: probe.running || change.running

    function label(value) {
        switch (value) {
        case "power-saver": return qsTr("Power saver")
        case "balanced": return qsTr("Balanced")
        case "performance": return qsTr("Performance")
        default: return qsTr("Unavailable")
        }
    }

    function refresh() {
        if (!busy) probe.running = true
    }

    function select(value) {
        if (busy || value === current || !profiles.includes(value)) return
        error = ""
        change.command = ["powerprofilesctl", "set", value]
        change.running = true
    }

    Process {
        id: probe
        command: ["powerprofilesctl", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const profiles = []
                let active = ""
                for (const line of text.split("\n")) {
                    const match = line.match(/^\s*(\*)?\s*(performance|balanced|power-saver):/)
                    if (!match) continue
                    profiles.push(match[2])
                    if (match[1]) active = match[2]
                }
                power.profiles = profiles
                power.current = active
            }
        }
    }

    Process {
        id: change
        onExited: code => {
            if (code !== 0) power.error = qsTr("Could not switch power profile. Check that power-profiles-daemon is running.")
            Qt.callLater(power.refresh)
        }
    }
}
