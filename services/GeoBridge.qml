pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// GeoBridge — optional telemetry bridge to ~/Projects/geo-lidar/daemon/geo_daemon.py.
// geo_daemon.py publishes atomically to ~/Projects/geo-lidar/daemon/cache/state.json.
// When the daemon is not running, available === false and NOTHING polls (zero timers).
Singleton {
    id: root

    property bool available: false
    property var hops: []                      // active remote endpoints / trail hops from state.json
    property real lat: 0
    property real lon: 0
    property string place: ""
    property string source: ""
    property real distanceKm: 0
    property string asnOrg: ""

    readonly property string statePath: Quickshell.env("HOME") + "/Projects/geo-lidar/daemon/cache/state.json"

    property var _pendingData: null

    function _clear() {
        root.available = false
        root.hops = []
        root.lat = 0
        root.lon = 0
        root.place = ""
        root.source = ""
        root.distanceKm = 0
        root.asnOrg = ""
        root._pendingData = null
    }

    function _apply(d) {
        if (!d || typeof d !== "object") { _clear(); return }
        const loc = d.location || {}
        root.lat = typeof loc.lat === "number" ? loc.lat : 0
        root.lon = typeof loc.lon === "number" ? loc.lon : 0
        root.place = String(loc.label || "")
        root.source = String(loc.source || "")

        const tgt = d.target || {}
        root.distanceKm = typeof tgt.km === "number" ? tgt.km : 0
        root.asnOrg = (d.asn && d.asn.org) ? String(d.asn.org) : ""

        // Prefer explicit hops if present, else target.sockets (active remote hops), else breadcrumb trail
        if (Array.isArray(d.hops)) {
            root.hops = d.hops
        } else if (Array.isArray(tgt.sockets) && tgt.sockets.length > 0) {
            root.hops = tgt.sockets
        } else if (Array.isArray(d.trail)) {
            root.hops = d.trail
        } else {
            root.hops = []
        }
        root.available = true
    }

    // Event-driven watch on state.json — no polling timer when daemon is absent
    FileView {
        id: stateFile
        path: root.statePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const raw = text()
                if (!raw || !raw.trim()) { root._clear(); return }
                root._pendingData = JSON.parse(raw)
                // Verify geo_daemon.py is actually running (don't treat stale cache files as live)
                if (!aliveCheck.running) aliveCheck.running = true
            } catch (e) {
                root._clear()
            }
        }
        onLoadFailed: root._clear()
    }

    // the daemon can die after its last write (state.json then never changes): re-check only while live
    Timer { interval: 30000; repeat: true; running: root.available; onTriggered: if (!aliveCheck.running) aliveCheck.running = true }

    Process {
        id: aliveCheck
        command: ["pgrep", "-f", "geo_daemon\\.py"]
        onExited: (code) => {
            if (code === 0 && root._pendingData) {
                root._apply(root._pendingData)
            } else {
                root._clear()
            }
        }
    }
}
