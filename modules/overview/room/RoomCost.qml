pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// RoomCost — what each window costs the computer, measured only while the dark room is open (tools/window-cost.py, every
// two seconds). RoomWindow draws a window's share of one processor core as a hairline on its lower edge, RoomFoot says it.
Item {
    id: cost
    required property var ov                    // RoomOverview
    readonly property bool wanted: ov.open && ov.running
    property var byPid: ({})                    // { pid: [share of one core, GiB] }
    // the processes behind the windows, and how many windows each has
    readonly property var windowsOf: { const n = {}; for (const a in ov.wins) for (const p of ov.wins[a].pids) n[p] = (n[p] || 0) + 1; return n }
    readonly property string pids: Object.keys(windowsOf).sort().join(" ")
    onPidsChanged: tell()
    onWantedChanged: { SystemStats.users = Math.max(0, SystemStats.users + (wanted ? 1 : -1)); if (!wanted) byPid = {} }
    Component.onDestruction: if (wanted) SystemStats.users = Math.max(0, SystemStats.users - 1)

    // [share of one core, GiB, how many windows share it] or null when it is not known
    function of(win) {
        const known = win ? win.pids.filter(p => byPid[p]) : []
        return known.length ? [known.reduce((s, p) => s + byPid[p][0], 0), known.reduce((s, p) => s + byPid[p][1], 0), Math.max(...known.map(p => windowsOf[p] || 1))] : null
    }
    function say(win) {
        const c = of(win)
        if (!c) return ""
        const use = qsTr("%1 % of one core, %2 GB").arg(Math.round(c[0] * 100)).arg(c[1].toFixed(1))
        return c[2] > 1 ? qsTr("%1 with its %2 windows").arg(use).arg(c[2]) : use
    }
    readonly property string machine: !SystemStats.cpuAvailable || !(SystemStats.memTotalGiB > 0) ? ""
        : [qsTr("Processor %1 %").arg(Math.round(SystemStats.cpu * 100)), qsTr("Memory %1 of %2 GB").arg(SystemStats.memUsedGiB.toFixed(1)).arg(Math.round(SystemStats.memTotalGiB))]
            .concat(SystemStats.cpuTemp > 0 ? [Math.round(SystemStats.cpuTemp) + " °C"] : []).join("     ")

    function tell() { if (meter.running) meter.write(pids + "\n") }
    Process {
        id: meter
        running: cost.wanted
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellDir + "/tools/window-cost.py", String(SystemStats.sampleIntervalMs / 1000)]
        onStarted: cost.tell()
        stdout: SplitParser {
            onRead: line => {
                if (!cost.wanted) return
                try { cost.byPid = JSON.parse(line) } catch (e) { console.warn("RoomCost: " + e) }
            }
        }
    }
}
