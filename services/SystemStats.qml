pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// SystemStats — CPU and memory use, read from /proc every 2s (only while someone uses it: `wanted`).
Singleton {
    id: root
    property int users: 0                  // modules increment/decrement this
    readonly property bool wanted: users > 0
    property real cpu: 0                   // 0..1
    property bool cpuAvailable: false
    property real mem: 0                   // 0..1
    property real memUsedGiB: 0
    property real memTotalGiB: 0
    property var _last: null
    onWantedChanged: if (!wanted) { _last = null; cpuAvailable = false }
    property real cpuTemp: 0               // °C (k10temp / coretemp / zenpower, else thermal_zone0)
    property string _tempPath: ""
    Process {
        running: true
        command: [Quickshell.shellDir + "/tools/hwmon-probe.sh"]
        stdout: StdioCollector { onStreamFinished: root._tempPath = text.trim() }
    }
    FileView {
        id: temp; path: root._tempPath; blockLoading: true; printErrors: false
        onLoaded: root.cpuTemp = parseInt(text()) / 1000
    }

    Timer {
        interval: 2000; running: root.wanted; repeat: true; triggeredOnStart: true
        onTriggered: { stat.reload(); meminfo.reload(); if (root._tempPath) temp.reload() }
    }
    FileView {
        id: stat; path: "/proc/stat"; blockLoading: true; printErrors: false
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
            const idle = f[3] + (f[4] || 0), total = f.reduce((a, b) => a + b, 0)
            if (root._last) {
                const dt = total - root._last.total, di = idle - root._last.idle
                if (dt > 0) {
                    root.cpu = Math.max(0, Math.min(1, 1 - di / dt))
                    root.cpuAvailable = true
                }
            }
            root._last = { total: total, idle: idle }
        }
    }
    FileView {
        id: meminfo; path: "/proc/meminfo"; blockLoading: true; printErrors: false
        onLoaded: {
            const m = {}
            for (const l of text().split("\n")) { const p = l.split(/:\s+/); if (p.length === 2) m[p[0]] = parseInt(p[1]) }
            if (m.MemTotal) {
                root.memTotalGiB = m.MemTotal / 1048576
                root.memUsedGiB = (m.MemTotal - (m.MemAvailable || 0)) / 1048576
                root.mem = root.memUsedGiB / root.memTotalGiB
            }
        }
    }
}
