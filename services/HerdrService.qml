pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "herdr/HerdrParse.js" as HP

// HerdrService — live Herdr agent state for HerdrModule / HerdrDrawer.
// Sources: `hc events --json` (stream: first line is a full snapshot; on any non-title delta the stream is
// restarted to get a fresh snapshot), `herdr-app ls` (spaces → panes) and `herdr-app status` (focused agent),
// polled every 3s. Strictly refcounted: nothing runs while users === 0.
// History (24h, YOU focus + per-agent state spans): ~/.local/state/chameleon/herdr-history.json, written on state changes.
Singleton {
    id: root

    property int users: 0
    readonly property bool active: users > 0
    readonly property int tickMs: 3000
    readonly property string execPath: Quickshell.env("HOME") + "/.local/bin:" + Quickshell.env("HOME") + "/.cargo/bin:" + (Quickshell.env("PATH") || "/usr/local/bin:/usr/bin")
    function cmd(bin, args) { return ["/usr/bin/env", "PATH=" + execPath, bin].concat(args || []) }

    // ── public state ──
    property bool available: false
    property int needsYouCount: 0
    property int oldestWaitSeconds: 0
    property int workingCount: 0
    property int unseenFinishedCount: 0
    property var machines: []
    property var workspaces: []
    property string recentEventBanner: ""
    property var miniTraceBuckets: ["quiet", "quiet", "quiet", "quiet", "quiet", "quiet", "quiet", "quiet", "quiet", "quiet", "quiet", "quiet"]
    property int historyRevision: 0          // bumps when history changes; trace views re-read traceLanes()
    readonly property bool herdrFocused: Hypr.activeWindow !== null && Hypr.activeWindow.class === "herdr-app"

    // ── internal ──
    property var agents: ({})
    property var lay: null
    property var foc: ({ agent: "", space: "", pane: "" })
    property var history: HP.emptyHistory()
    property double seenAtMs: Date.now()
    property bool streamOn: true
    property bool holdsHypr: false

    onActiveChanged: {
        if (active && !holdsHypr) { Hypr.windowUsers++; holdsHypr = true }
        else if (!active && holdsHypr) { Hypr.windowUsers--; holdsHypr = false }
        if (active) { historyFile.reload(); poll() }
    }

    function markSeen() { seenAtMs = Date.now(); recompute() }

    // Keyboard entry point: `qs ipc call herdr toggle` (bind it in Hyprland). The first HerdrModule to load owns it.
    signal toggleRequested(var owner)
    property var ipcOwner: null
    function claimIpc(item) { if (ipcOwner === null) ipcOwner = item }
    function releaseIpc(item) { if (ipcOwner === item) ipcOwner = null }
    IpcHandler {
        target: "herdr"
        function toggle(): void { root.toggleRequested(root.ipcOwner) }
        function status(): string {
            return JSON.stringify({ available: root.available, needsYou: root.needsYouCount, working: root.workingCount,
                                    oldestWaitSeconds: root.oldestWaitSeconds, unseenFinished: root.unseenFinishedCount })
        }
    }

    // `revision` is unused here; passing historyRevision makes a binding re-read when history changes
    function traceLanes(windowMs, revision) { return HP.lanes(history, Date.now(), windowMs) }
    function fmtWait(s) { return HP.fmtWait(s) }

    function recompute() {
        const m = HP.model(agents, lay, Date.now(), seenAtMs)
        workspaces = m.workspaces
        needsYouCount = m.needsYouCount
        oldestWaitSeconds = m.oldestWaitSeconds
        workingCount = m.workingCount
        unseenFinishedCount = m.unseenFinishedCount
        machines = m.machines
    }

    function applySnapshot(next) {
        const ev = HP.transitions(agents, next)
        agents = next
        available = true
        recompute()
        if (ev.length) { recentEventBanner = HP.bannerText(ev[0]); bannerTimer.restart() }
        record()
    }

    function record() {
        const you = herdrFocused ? foc.agent : ""
        const changed = HP.record(history, agents, you, Date.now(), tickMs)
        miniTraceBuckets = HP.buckets(history, Date.now())
        historyRevision++
        if (changed) saveTimer.restart()
    }

    function poll() {
        if (!active) return
        if (!lsProc.running) lsProc.running = true
        if (!statusProc.running) statusProc.running = true
    }

    // Read an agent's screen as clean paragraphs. Only the latest request is kept.
    property var readCb: null
    property string readPending: ""
    function readAgentOutput(address, cb) {
        readCb = cb
        if (readProc.running) { readPending = address; return }
        readProc.command = root.cmd("hc", ["read", String(address)])
        readProc.running = true
    }

    function cancelRead() { readCb = null; readPending = "" }

    function jumpToAgent(spaceId, address) {
        if (spaceId) Quickshell.execDetached(root.cmd("herdr-app", ["do", "space.select", "--id", String(spaceId)]))
        if (address) Quickshell.execDetached(root.cmd("herdr-app", ["do", "pane.focus", "--terminal", String(address)]))
        const w = (Hypr.clients || []).find(c => c.class === "herdr-app")
        if (!w) return
        if (Hypr.lua) Hyprland.dispatch('hl.dsp.focus({ window = "address:' + w.address + '" })')
        else Hyprland.dispatch("focuswindow address:" + w.address)
    }

    // ── processes ──
    Process {
        id: eventsProc
        command: root.cmd("hc", ["events", "--json"])
        running: root.active && root.streamOn
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("\"terminals\"") >= 0) {
                    const s = HP.snapshot(line)
                    if (s) root.applySnapshot(s)
                } else if (HP.isStateEvent(line)) {
                    resnap.restart()
                }
            }
        }
        onExited: (code, status) => {
            if (!root.active || !root.streamOn) return
            root.available = false
            retryTimer.restart()
        }
    }
    // restart the stream for a fresh snapshot after a burst of state events
    Timer { id: resnap; interval: 350; onTriggered: { root.streamOn = false; Qt.callLater(() => root.streamOn = true) } }
    Timer { id: retryTimer; interval: 5000; onTriggered: { root.streamOn = false; Qt.callLater(() => root.streamOn = true) } }

    Process {
        id: lsProc
        command: root.cmd("herdr-app", ["ls"])
        stdout: StdioCollector {
            onStreamFinished: {
                const l = HP.layout(text)
                if (l) { root.lay = l; root.recompute() }
            }
        }
    }
    Process {
        id: statusProc
        command: root.cmd("herdr-app", ["status"])
        stdout: StdioCollector { onStreamFinished: root.foc = HP.focus(text) }
    }
    Process {
        id: readProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.readCb) root.readCb(HP.cleanRead(text, 600))
                if (root.readPending !== "") {
                    const next = root.readPending
                    root.readPending = ""
                    root.readAgentOutput(next, root.readCb)
                }
            }
        }
    }

    Timer {
        interval: root.tickMs
        running: root.active
        repeat: true
        onTriggered: { root.poll(); root.recompute(); root.record() }
    }
    Timer { id: bannerTimer; interval: 4000; onTriggered: root.recentEventBanner = "" }

    // ── persistence ──
    FileView {
        id: historyFile
        path: Quickshell.env("HOME") + "/.local/state/chameleon/herdr-history.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const h = JSON.parse(text())
                if (h && h.agents && Array.isArray(h.you)) root.history = h
            } catch (e) {}
        }
    }
    Timer {
        id: saveTimer
        interval: 2000
        onTriggered: historyFile.setText(JSON.stringify(root.history) + "\n")
    }
}
