pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "herdr/HerdrParse.js" as HP
import "herdr/HerdrHistory.js" as HH
import "herdr/HerdrDemo.js" as HD
Singleton {
    id: root
    property int users: 0                // views (bar module, notch, drawer): 3 s poll + trace rebuild
    property int watchers: 0             // count-only holders (the pet's "waiting" badge): 15 s poll, no trace; the event stream stays live
    readonly property bool active: users > 0 || watchers > 0
    readonly property int tickMs: users > 0 ? 3000 : Math.round(15000 * Math.max(1, ContextProfile.pollScale))
    readonly property string execPath: Quickshell.env("HOME") + "/.local/bin:" + Quickshell.env("HOME") + "/.cargo/bin:" + (Quickshell.env("PATH") || "/usr/local/bin:/usr/bin")
    function cmd(bin, args) { return ["/usr/bin/env", "PATH=" + execPath, bin].concat(args || []) }
    property bool available: false; property bool missing: false      // Herdr is not installed: the bar leaves its button out
    property string errorMessage: ""
    property var offlineMachines: []
    property string machineFilter: ""
    property bool showIdle: false
    property string traceZoom: "1H"          // drawer prefs, kept across opens and restarts (saved with the history)
    property int lastTab: 0
    property var acked: ({})
    readonly property var queue: HP.queue(agents, acked)
    property var machineIDs: []
    property var machineGroups: []
    property var workspaces: []
    property var allWorkspaces: []
    property int needsYouCount: 0
    property int oldestWaitSeconds: 0
    property int workingCount: 0
    property int doneCount: 0
    property int unseenFinishedCount: 0
    property int idleSpacesCount: 0
    property var announcement: null
    property string recentEventBanner: announcement ? announcement.shortText : ""
    property var miniTraceLanes: []
    property int historyRevision: 0
    readonly property bool herdrFocused: Hypr.activeWindow !== null && Hypr.activeWindow.class === "herdr-app"
    property bool tailLoading: false
    property string tailAddress: ""
    property var tailParagraphs: []
    property var ipcViews: []
    readonly property var ipcOwner: ipcViews.find(view => view && view.visible) || ipcViews[0] || null
    property var snapshot: ({})
    property var agents: ({})
    property var lay: null
    property var foc: ({})
    property var history: HH.emptyHistory()
    property double seenAtMs: Date.now()
    property bool historyReady: false
    property bool streamOn: true
    // demo: invented agents + history (HerdrDemo.js) for screenshots / QA; herdr is not queried and nothing is saved
    property bool demo: false
    onDemoChanged: {
        if (demo) { cancelRead(); applyDemo() }
        else { historyReady = false; available = false; dismissAnnouncement(); snapshot = ({}); agents = ({}); history = HH.emptyHistory(); if (active) { historyFile.reload(); restartStream(100); poll() } }
    }
    function applyDemo() {
        const now = Date.now()
        lay = null; offlineMachines = []; foc = ({}); historyReady = true
        history = HD.history(now)
        applySnapshot(HP.snapshot(HD.line(now)))
    }
    property int announcementId: 0
    onActiveChanged: {
        if (active) {
            Hypr.windowUsers++
            if (demo) { applyDemo(); return }
            if (!historyReady) historyFile.reload()
            streamOn = true
            snapshotDeadline.restart()
            poll()
        } else {
            Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)
            if (historyReady) {
                HH.recordAgents(history, {}, Date.now())
                HH.recordYou(history, "", "", Date.now())
                saveHistory()
            }
            available = false
            snapshotDeadline.stop(); retryTimer.stop(); resnap.stop(); resnapLimit.stop()
            lsProc.running = false
            statusProc.running = false
            offlinePoll.stop()
            offlineProc.running = false
            requestTail("")
            readProc.running = false
            foc = ({})
            dismissAnnouncement()
        }
    }
    onHerdrFocusedChanged: if (active && !demo) {
        if (herdrFocused) statusProc.running = true
        else { foc = ({}); record() }
    }
    signal toggleRequested(var owner)
    signal openTabRequested(var owner, int tabIndex)
    function claimIpc(item) { ipcViews = ipcViews.concat([item]) }
    function releaseIpc(item) { ipcViews = ipcViews.filter(view => view !== item) }
    IpcHandler {
        target: "herdr"
        function toggle(): void { root.toggleRequested(root.ipcOwner) }
        function openTab(tabIndex: int): void { root.openTabRequested(root.ipcOwner, tabIndex) }
        function demo(on: bool): void { root.demo = on }
        function status(): string {
            return JSON.stringify({ available: root.available, errorMessage: root.errorMessage, needsYou: root.needsYouCount,
                working: root.workingCount, done: root.doneCount, unseenFinished: root.unseenFinishedCount,
                idleSpaces: root.idleSpacesCount, oldestWaitSeconds: root.oldestWaitSeconds, offlineMachines: root.offlineMachines,
                machineFilter: root.machineFilter, showIdle: root.showIdle })
        }
    }
    function markSeen() { seenAtMs = Date.now(); recompute(); savePrefs() }
    function acknowledge(address) {
        const key = String(address || "")
        if (!key || !queue.some(agent => agent.address === key)) return
        acked = Object.assign({}, acked, { [key]: Date.now() })
        savePrefs()
    }
    function acknowledgeAll() {
        const rows = queue
        if (!rows.length) return
        const now = Date.now(), next = Object.assign({}, acked)
        for (const agent of rows) next[agent.address] = now
        acked = next
        savePrefs()
    }
    function setTraceZoom(z) { if (traceZoom !== z) { traceZoom = z; savePrefs() } }
    function setLastTab(i) { if (lastTab !== i) { lastTab = i; savePrefs() } }
    property bool prefsTouched: false        // changed before the file loaded: keep these, don't restore older ones
    function savePrefs() { if (!historyReady) { prefsTouched = true; return } if (!saveTimer.running) saveTimer.start() }
    function dismissAnnouncement() { announcement = null; bannerTimer.stop() }
    function setMachineFilter(id) { machineFilter = String(id || ""); recompute(); updateTrace(Date.now()); savePrefs() }
    function toggleShowIdle() { showIdle = !showIdle; recompute(); savePrefs() }
    function fmtWait(s) { return HP.fmtWait(s) }
    function traceData(rangeSec, revision) { return HH.buildTrace(history, rangeSec || 3600, Date.now(), machineFilter, 12) }
    function recompute() {
        const m = HP.model(snapshot, lay, Date.now(), seenAtMs, machineFilter, showIdle)
        machineFilter = HP.effectiveFilter(m.machineIDs, machineFilter)
        agents = m.agents
        machineIDs = m.machineIDs
        machineGroups = m.machineGroups
        workspaces = m.workspaces
        allWorkspaces = m.allWorkspaces
        needsYouCount = m.needsYouCount
        oldestWaitSeconds = m.oldestWaitSeconds
        workingCount = m.workingCount
        doneCount = m.doneCount
        unseenFinishedCount = m.unseenFinishedCount
        idleSpacesCount = m.idleSpacesCount
    }
    function applySnapshot(next) {
        if (!next) return
        const hadBefore = available
        const before = agents
        snapshot = next
        available = true
        errorMessage = ""
        snapshotDeadline.stop()
        resnap.stop(); resnapLimit.stop()
        recompute()
        const note = hadBefore ? HP.announcementFor(HP.transitions(before, agents)) : null
        if (note) { announcement = Object.assign({ id: ++announcementId }, note); bannerTimer.restart() }
        record()
    }
    function updateTrace(now) {
        miniTraceLanes = HH.miniLanes(history, now, machineFilter)
        historyRevision++
    }
    onUsersChanged: if (users > 0 && historyReady) updateTrace(Date.now())   // a view opened: catch its trace up
    function record() {
        if (!active || !historyReady) return
        const now = Date.now()
        const a = agents[foc.agent]
        const space = herdrFocused ? foc.space || (a ? a.spaceId : "") : ""
        const workspace = space ? Object.values(agents).find(agent => agent.spaceId === space) : null
        const focusChanged = HH.recordYou(history, space, workspace ? workspace.spaceName : "", now)
        const changed = HH.recordAgents(history, available ? agents : {}, now)
        if ((changed || focusChanged) && !saveTimer.running) saveTimer.start()
        if (users > 0) updateTrace(now)   // only views draw the trace; watchers just count
    }
    function poll() {
        if (!active || demo) return
        lsProc.running = true
        if (herdrFocused) statusProc.running = true
        if (!offlinePoll.running) { offlineProc.running = true; offlinePoll.start() }
    }
    property int readGeneration: 0
    property var readPending: null
    property var readJob: null
    property string readText: ""
    function requestTail(address) {
        const next = String(address || "")
        if (next !== tailAddress) {
            readGeneration++
            tailParagraphs = []
            tailLoading = Boolean(next)
        }
        tailAddress = next
        if (!next) { cancelRead(); tailParagraphs = []; return }
        if (demo) { tailLoading = false; tailParagraphs = HD.tail(); return }
        queueRead({ address: next, generation: readGeneration, tail: true })
    }
    function cancelRead() { readGeneration++; readPending = null; tailLoading = false }
    function queueRead(job) {
        if (!job.address || !active) {
            tailLoading = false
            return
        }
        readPending = job
        startRead()
    }
    function startRead() {
        if (!active || readJob || !readPending) return
        readJob = readPending
        readPending = null
        readText = ""
        readProc.command = root.cmd("hc", ["read", readJob.address, "--lines", "20"])
        readProc.running = true
        readTimeout.restart()
    }
    function finishRead(code) {
        readTimeout.stop()
        const job = readJob
        readJob = null
        if (job && active && job.generation === readGeneration) {
            const result = code === 0 ? HP.cleanRead(readText, 2) : []
            if (job.tail && job.address === tailAddress) {
                if (code === 0 || tailLoading) tailParagraphs = result
                tailLoading = false
            }
        }
        Qt.callLater(startRead)
    }
    property var jumpJob: null
    property string jumpError: ""
    signal jumpSucceeded()
    function jumpToAgent(address, acknowledgeOnSuccess) {
        if (demo || !address || jumpJob || jumpProc.running) return
        const agent = agents[address]
        jumpJob = { address, acknowledgeOnSuccess, since: agent ? agent.sinceMs : -1, state: agent ? agent.state : "" }
        jumpError = ""
        jumpProc.command = cmd("herdr-app", ["do", "agent.focus", "--terminal", address])
        jumpProc.running = true
        jumpLimit.restart()
    }
    function finishJump(code) {
        const job = jumpJob
        jumpJob = null
        jumpLimit.stop()
        if (!job) return
        if (code !== 0) { jumpError = qsTr("[!] Could not focus agent"); return }
        const w = (Hypr.clients || []).find(c => c.class === "herdr-app")
        if (w && Hypr.lua) Hyprland.dispatch("hl.dsp.focus({ window = " + JSON.stringify("address:" + w.address) + " })")
        else if (w) Hyprland.dispatch("focuswindow address:" + w.address)
        const agent = agents[job.address]
        if (job.acknowledgeOnSuccess && agent && available && agent.sinceMs === job.since && agent.state === job.state) acknowledge(job.address)
        if (!job.acknowledgeOnSuccess) jumpSucceeded()
    }
    function restartStream(delay) { snapshotDeadline.stop(); resnap.stop(); resnapLimit.stop(); streamOn = false; retryTimer.interval = delay; retryTimer.restart() }
    function streamFailed(code) {
        if (demo) return
        available = false; missing = code === 3      // 3: tools/pdeath-exec.sh found no such program
        errorMessage = missing ? "" : "Herdr isn’t answering. Open Herdr to start it."
        record()
        restartStream(5000)
    }
    Process {
        id: eventsProc
        command: root.cmd(Quickshell.shellDir + "/tools/pdeath-exec.sh", ["hc", "events", "--json"])
        running: root.active && root.streamOn && !root.demo
        stdout: SplitParser {
            onRead: line => {
                if (!root.active || !root.streamOn) return
                const data = HP.snapshot(line)
                if (data) root.applySnapshot(data)
                else if (HP.isStateEvent(line)) { resnap.restart(); if (!resnapLimit.running) resnapLimit.start() }
            }
        }
        onExited: code => { if (root.active && root.streamOn && !root.demo) { if (code === 15) root.restartStream(100); else root.streamFailed(code) } }      // 15: ended by us
    }
    Timer { id: resnap; interval: 350; onTriggered: if (root.active && !root.demo) root.restartStream(100) }
    Timer { id: resnapLimit; interval: 1200; onTriggered: if (root.active && !root.demo) root.restartStream(100) }
    Timer { id: retryTimer; onTriggered: if (root.active) { root.streamOn = true; snapshotDeadline.restart() } }
    Timer { id: snapshotDeadline; interval: 18000; onTriggered: if (root.active) root.streamFailed() }
    Process {
        id: lsProc
        command: root.cmd("herdr-app", ["ls"])
        stdout: StdioCollector { onStreamFinished: if (root.active && !root.demo) { const l = HP.layout(text); if (l && JSON.stringify(l) !== JSON.stringify(root.lay)) { root.lay = l; root.recompute(); root.record() } } }
    }
    Process {
        id: statusProc
        command: root.cmd("herdr-app", ["status"])
        stdout: StdioCollector { onStreamFinished: if (root.active && root.herdrFocused && !root.demo) { root.foc = HP.focus(text); root.record() } }
    }
    Process {
        id: offlineProc
        command: root.cmd("hc", ["ls", "--json"])
        stdout: StdioCollector { onStreamFinished: if (root.active && !root.demo) { const names = HP.offlineMachines(text); if (names !== null) root.offlineMachines = names } }
    }
    Process {
        id: readProc
        stdout: StdioCollector { onStreamFinished: root.readText = text }
        onExited: code => Qt.callLater(() => root.finishRead(code))
    }
    Process { id: jumpProc; onExited: (code, status) => root.finishJump(status === 0 ? code : -1) }
    Timer { id: jumpLimit; interval: 6000; onTriggered: { root.finishJump(-1); jumpProc.running = false } }
    Timer { id: readTimeout; interval: 6000; onTriggered: readProc.running = false }
    Timer { interval: root.tickMs; running: root.active; repeat: true; onTriggered: { root.poll(); root.recompute(); root.record() } }
    Timer { id: offlinePoll; interval: Math.round(15000 * Math.max(1, ContextProfile.pollScale)); repeat: true; onTriggered: if (root.active && !root.demo && !offlineProc.running) offlineProc.running = true }
    Timer { id: bannerTimer; interval: 5000; onTriggered: root.dismissAnnouncement() }
    function loadHistory(data) {
        if (historyReady || demo) return
        history = HH.normalizeOnLoad(data, data ? data.savedAtMs : 0, Date.now())
        const p = prefsTouched ? {} : ((data && data.prefs) || {})
        if (typeof p.machine === "string") machineFilter = p.machine
        if (typeof p.showIdle === "boolean") showIdle = p.showIdle
        if (["1H", "6H", "24H"].indexOf(p.zoom) >= 0) traceZoom = p.zoom
        if (p.tab === 0 || p.tab === 1 || p.tab === 2) lastTab = p.tab
        if (Number(p.seenAt) > 0 && Number(p.seenAt) <= Date.now()) seenAtMs = Number(p.seenAt)   // unseen count survives restarts
        if (p.acked && typeof p.acked === "object" && !Array.isArray(p.acked)) {
            const now = Date.now(), loaded = {}
            for (const address of Object.keys(p.acked)) {
                const stamp = Number(p.acked[address])
                if (address && Number.isFinite(stamp) && stamp > 0 && stamp <= now) loaded[address] = stamp
            }
            acked = loaded
        }
        historyReady = true
        recompute()
        if (prefsTouched) { prefsTouched = false; savePrefs() }
        record()
    }
    function saveHistory() {
        saveTimer.stop()
        if (demo) return
        const prefs = { machine: machineFilter, showIdle: showIdle, zoom: traceZoom, tab: lastTab, seenAt: seenAtMs, acked: acked }
        historyFile.setText(JSON.stringify(Object.assign({ savedAtMs: Date.now(), prefs: prefs }, history)) + "\n")
    }
    FileView {
        id: historyFile
        path: Quickshell.env("HOME") + "/.local/state/chameleon/herdr-history.json"
        printErrors: false
        atomicWrites: true
        onLoaded: root.loadHistory(HP.parse(text()))
        onLoadFailed: root.loadHistory(null)
    }
    Timer { id: saveTimer; interval: 250; onTriggered: root.saveHistory() }
}
