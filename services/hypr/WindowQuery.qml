pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

Process {
    id: query
    required property bool wanted
    property var workspace: ({ id: 1, name: "1" })
    property var window: null
    property var clients: []
    property var monitors: []                 // each monitor's specialWorkspace: which drop-down shows where
    property var previousSections: []
    property bool pending: false
    signal snapshotReady()

    function request() {
        if (!wanted) return
        if (running) {
            pending = true
            return
        }
        pending = false
        running = true
    }

    onWantedChanged: if (!wanted) pending = false
    onExited: if (pending) Qt.callLater(flushPending)

    function flushPending() {
        if (pending && !running) request()
    }

    function publish(text) {
        const parts = text.split(/^---$/m).map(part => part.trim())
        if (parts[0] !== previousSections[0]) {
            try {
                const next = JSON.parse(parts[0] || "{}")
                if (next && next.id !== undefined) workspace = next
            } catch (error) {}
        }
        if (parts[1] !== previousSections[1] || !previousSections.length) {
            try {
                const next = JSON.parse(parts[1] || "null")
                window = next && next.address ? next : null
            } catch (error) {}
        }
        if (parts[2] !== previousSections[2] || !previousSections.length) {
            try {
                const next = JSON.parse(parts[2] || "[]")
                clients = Array.isArray(next) ? next : []
            } catch (error) {}
        }
        if (parts[3] !== previousSections[3] || !previousSections.length) {
            try {
                const next = JSON.parse(parts[3] || "[]")
                monitors = Array.isArray(next) ? next : []
            } catch (error) {}
        }
        previousSections = parts
        snapshotReady()
    }

    stdout: StdioCollector {
        onStreamFinished: query.publish(text)
    }
}
