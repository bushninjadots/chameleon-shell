pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// BrightnessService — backlight via brightnessctl. `brightness` 0..1; set() is rate-limited (one process at a time).
Singleton {
    id: root
    property real brightness: 1
    property bool available: false
    property int users: 0                  // refcount: polls only while a slider/dial shows brightness
    property real _pending: -1

    function set(v) {
        v = Math.max(0.01, Math.min(1, v)); brightness = v; _pending = v
        if (!setter.running) flush()
    }
    function flush() {
        if (_pending < 0) return
        setter.command = ["brightnessctl", "-q", "set", Math.round(_pending * 100) + "%"]
        _pending = -1; setter.running = true
    }
    Process { id: setter; onExited: root.flush() }
    Process {
        id: reader; running: true
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(",")
                if (p.length >= 5) { root.available = true; if (root._pending < 0 && !setter.running) root.brightness = parseInt(p[3]) / 100 }
            }
        }
    }
    function refresh() { if (!reader.running) reader.running = true }
    // one read at startup (sets `available`), then polling only while users > 0; the OSD path calls refresh() itself
    Timer { interval: 5000; running: root.users > 0; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }
}
