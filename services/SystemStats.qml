pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "stats/StatsParse.js" as P

// SystemStats — CPU and memory use, read from /proc every 2s (only while someone uses it: `users`).
// `detailUsers` (the Bento telemetry card) adds per-core use, 2-minute histories (CPU, memory, temperature, GPU,
// network) and tools/telemetry-probe.sh every 4 s (GPU busy, clock, root disk, top processes), every 10 s while only the
// desktop widget shows it (`deskUsers`, counted in detailUsers too). Zero work when idle.
Singleton {
    id: root
    property int users: 0                  // modules increment/decrement this
    property int detailUsers: 0            // the telemetry card (implies a user)
    property int deskUsers: 0
    readonly property bool wanted: users > 0 || detailUsers > 0
    readonly property bool detailed: detailUsers > 0
    property real cpu: 0                   // 0..1
    property bool cpuAvailable: false
    property real mem: 0                   // 0..1
    property real memUsedGiB: 0
    property real memTotalGiB: 0
    property var _last: null
    property real cpuTemp: 0               // °C (k10temp / coretemp / zenpower, else thermal_zone0)
    property string _tempPath: ""

    // ── detail (telemetry card) ──
    property var cores: []                 // per-thread 0..1
    property var _lastCores: null
    property var cpuHist: []
    property var memHist: []
    property var tempHist: []
    property var gpuHist: []
    property var rxHist: []
    property var txHist: []
    property real gpu: -1                  // 0..1, -1 = no busy counter
    property real cpuMhz: 0
    property real diskUsed: 0
    property real diskSize: 0
    readonly property int sampleIntervalMs: Math.round(2000 * ContextProfile.pollScale)
    readonly property int historySpanSecs: Math.max(0, Math.round((cpuHist.length - 1) * sampleIntervalMs / 1000))
    property double _lastSampleAt: 0
    function clearHistory() {
        cpuHist = []; memHist = []; tempHist = []; gpuHist = []; rxHist = []; txHist = []
        _lastSampleAt = 0
    }
    onSampleIntervalMsChanged: clearHistory()
    property var topProcs: []              // [{ name, cpu, mem }]

    onWantedChanged: if (!wanted) { _last = null; cpuAvailable = false; _lastCores = null }
    onDetailedChanged: {
        if (detailed) return
        gpu = -1; topProcs = []
        _lastCores = null; cores = []
        clearHistory()
    }

    Process {
        id: hwmonProbe
        running: root.wanted && !root._hwmonProbed
        onExited: root._hwmonProbed = true
        command: [Quickshell.shellDir + "/tools/hwmon-probe.sh"]
        stdout: StdioCollector { onStreamFinished: root._tempPath = text.trim() }
    }
    property bool _hwmonProbed: false
    FileView {
        id: temp; path: root._tempPath; blockLoading: true; printErrors: false
        onLoaded: { const v = Number(text().trim()); if (root.wanted && Number.isFinite(v)) root.cpuTemp = v / 1000 }
    }

    Timer {
        interval: root.sampleIntervalMs; running: root.wanted; repeat: true; triggeredOnStart: true
        onTriggered: {
            stat.reload(); meminfo.reload(); if (root._tempPath) temp.reload()
            if (!root.detailed) return
            const now = Date.now()
            if (root._lastSampleAt && (now <= root._lastSampleAt || now - root._lastSampleAt > root.sampleIntervalMs * 2)) root.clearHistory()
            root._lastSampleAt = now
            root.cpuHist = P.push(root.cpuHist, root.cpuAvailable ? root.cpu : 0)
            root.memHist = P.push(root.memHist, root.mem)
            root.tempHist = P.push(root.tempHist, root.cpuTemp)
            root.gpuHist = P.push(root.gpuHist, Math.max(0, root.gpu))
            root.rxHist = P.push(root.rxHist, NetworkService.rxRate)
            root.txHist = P.push(root.txHist, NetworkService.txRate)
        }
    }
    Timer {
        interval: Math.round((root.detailUsers > root.deskUsers ? 4000 : 10000) * ContextProfile.pollScale); running: root.detailed; repeat: true; triggeredOnStart: true
        onTriggered: if (!probe.running) probe.running = true
    }
    Process {
        id: probe
        command: [Quickshell.shellDir + "/tools/telemetry-probe.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.detailed) return
                const p = P.parseProbe(text)
                if (!p) return
                root.gpu = p.gpu
                root.cpuMhz = p.mhz
                root.diskUsed = p.diskUsed
                root.diskSize = p.diskSize
                root.topProcs = p.top
            }
        }
    }
    FileView {
        id: stat; path: "/proc/stat"; blockLoading: true; printErrors: false
        onLoaded: {
            if (!root.wanted) return
            const s = P.parseStat(text())
            const u = P.usage(root._last, s.all)
            if (u >= 0) { root.cpu = u; root.cpuAvailable = true }
            root._last = s.all
            if (root.detailed) {
                if (root._lastCores) root.cores = P.coreUsage(root._lastCores, s.cores)
                root._lastCores = s.cores
            }
        }
    }
    FileView {
        id: meminfo; path: "/proc/meminfo"; blockLoading: true; printErrors: false
        onLoaded: {
            if (!root.wanted) return
            const m = {}
            for (const l of text().split("\n")) { const p = l.split(/:\s+/); if (p.length === 2) m[p[0]] = parseInt(p[1]) }
            if (m.MemTotal > 0 && Number.isFinite(m.MemAvailable)) {
                root.memTotalGiB = m.MemTotal / 1048576
                root.memUsedGiB = Math.max(0, Math.min(m.MemTotal, m.MemTotal - m.MemAvailable)) / 1048576
                root.mem = root.memUsedGiB / root.memTotalGiB
            }
        }
    }
}
