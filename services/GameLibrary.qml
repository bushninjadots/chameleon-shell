pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "games/LibraryRules.js" as Rules

// GameLibrary — every game on this computer (tools/games.py: Steam, Heroic, Lutris, Faugus, Anker Launcher, folders of games) plus the
// installed apps GameService knows, and the one that runs now. Reads the list when the panel opens; follows a game only from
// its start to its end. Nothing runs in between.
Singleton {
    id: root
    readonly property string tool: Quickshell.shellDir + "/tools/games.py"
    readonly property var cfg: (ShellState.layout || {}).games || ({})
    readonly property var pins: Rules.tidyPins(cfg.pins)
    readonly property var folders: Array.isArray(cfg.folders) ? cfg.folders.filter(f => typeof f === "string" && f) : []
    readonly property var games: Rules.merge(found, GameService.installed, log)
    property var found: []
    property var log: ({})
    property var autoFolders: []              // the folders the last look went through, yours included
    property string runner: ""                // what starts Windows games: umu-run | wine | ""
    property bool checked: false              // looked at least once since the shell started
    property double lookedMs: 0
    property string error: ""
    readonly property string unread: qsTr("Your games could not be read.")

    function byId(id) { return games.find(g => g.id === id) || null }
    function shown(tab, query) { return Rules.shown(games, tab, query, pins) }
    function write(key, list) { const err = ShellState.set("layout", "games." + key, list); if (err) { console.warn("chameleon:", err); error = err.replace(/^ERR: /, "") } }
    function togglePin(id) { write("pins", pins.includes(id) ? pins.filter(p => p !== id) : [id].concat(pins)) }
    function addFolder(path) { const p = String(path || "").trim().replace(/(.)\/+$/, "$1"); if (p && !folders.includes(p)) write("folders", folders.concat([p])) }
    function removeFolder(path) { write("folders", folders.filter(f => f !== path)) }

    // ── the list ──
    property int users: 0                     // open panels and settings pages (UsersDemand)
    onUsersChanged: if (users > 0) { know.restart(); if (Date.now() - lookedMs > 15000) refresh() }
    onFoldersChanged: if (checked) refresh()
    property bool again: false
    function refresh() {
        if (lister.running) { again = true; return }
        const argv = ["python3", "-I", tool, "list"]
        for (const f of folders) argv.push("--folder", f)
        lister.command = argv; lister.running = true
    }
    // the desktop widget stands there all day: it looks again now and then instead of holding a `users` count
    function freshen(ms) { if (!lister.running && Date.now() - lookedMs > ms) refresh() }

    // the panel hangs from the bar's gamepad: the one on this display opens it. Without a gamepad: the page with its settings
    signal panelAsked(string output)
    property bool panelTaken: false
    function openPanel(output) {
        panelTaken = false; panelAsked(output)
        if (!panelTaken) { Ui.settingsTab = "panels/games"; Ui.settingsOpen = true }
    }

    function take(text) {
        let d = null
        try { d = JSON.parse(text) } catch (e) { return false }
        if (!d || !Array.isArray(d.games)) return false
        if (JSON.stringify(d.games) !== JSON.stringify(found)) found = d.games
        log = d.log || {}; autoFolders = Array.isArray(d.folders) ? d.folders : []; runner = String(d.runner || "")
        return true
    }
    Process {
        id: lister
        stdout: StdioCollector { id: listOut }
        stderr: StdioCollector { id: listErr }
        onExited: code => {
            if (code !== 0 || !root.take(listOut.text)) { console.warn("chameleon: games.py list:", listErr.text); root.error = root.unread }
            else { if (root.error === root.unread) root.error = ""; if (listErr.text) console.warn("chameleon: games.py:", listErr.text) }
            root.checked = true; root.lookedMs = Date.now()
            if (root.again) { root.again = false; root.refresh() }
        }
    }
    Process { id: cached; command: ["python3", "-I", root.tool, "cached"]; stdout: StdioCollector { id: cachedOut } onExited: if (!root.checked) root.take(cachedOut.text) }
    // a game that downloads: follow it while somebody looks
    Timer { interval: 8000; repeat: true; running: root.users > 0 && root.found.some(g => g.progress >= 0); onTriggered: root.refresh() }

    // ── playing ──
    property var run: ({ id: "" })            // { id, since, pids } from games.py watch
    property string starting: ""
    readonly property var windows: GameService.live ? Hyprland.toplevels.values.map(t => ({ address: "0x" + String(t.address || "").replace(/^0x/, ""), class: String(t.lastIpcObject?.class || ""), pid: Number(t.lastIpcObject?.pid) || 0 })) : []
    // an installed app that is a game: running while it has a window
    readonly property string runApp: {
        for (const w of windows) { const e = w.class ? AppCatalog.entryForClass(w.class) : null; if (e && byId("app:" + e.id)) return "app:" + e.id }
        return ""
    }
    property double appSince: 0
    onRunAppChanged: if (runApp) { appSince = Date.now() / 1000; if (starting === runApp) starting = "" }
    readonly property string runId: run.id || runApp
    readonly property var current: runId ? byId(runId) : null
    readonly property double since: run.id ? run.since : appSince
    property double now: Date.now() / 1000
    readonly property string runTime: Rules.clock(now - since)
    Timer { interval: 20000; repeat: true; running: root.runId !== ""; triggeredOnStart: true; onTriggered: root.now = Date.now() / 1000 }

    signal launched()                         // it is on its way
    function play(id) {
        const g = byId(id)
        if (!g || g.installed === false || starting !== "") return
        if (runId === id) { goTo(); return }
        error = ""; starting = id
        startLimit.restart()
        if (g.app) { AppCatalog.launch(g.app); starter.command = ["python3", "-I", tool, "played", id] }
        else { starter.command = ["python3", "-I", tool, "start", id]; follow(id) }
        starter.running = true
    }
    Process {
        id: starter
        stderr: StdioCollector { id: startErr }
        onExited: code => { if (code === 0) { root.launched(); root.refresh() } else { root.starting = ""; root.follow(""); root.error = startErr.text.trim() || qsTr("The game could not be started.") } }
    }
    Timer { id: startLimit; interval: 240000; onTriggered: root.starting = "" }
    function nextProgram(id) { if (!programmer.running) { programmer.command = ["python3", "-I", tool, "program", id]; programmer.running = true } }
    Process { id: programmer; onExited: root.refresh() }

    property var follows: null                // the next watch to start once the present one has ended
    function follow(id) {
        const argv = [Quickshell.shellDir + "/tools/pdeath-exec.sh", "python3", "-I", tool, "watch"].concat(id ? [id] : [])
        if (watcher.running) { follows = argv; watcher.running = false }
        else { watcher.command = argv; watcher.running = true }
    }
    Process {
        id: watcher
        stdout: SplitParser {
            onRead: line => {
                let d = null
                try { d = JSON.parse(line) } catch (e) { return }
                const was = root.run.id
                root.run = d && d.id ? d : { id: "" }
                if (root.run.id === root.starting) root.starting = ""
                if (root.run.id !== was) { root.now = Date.now() / 1000; if (!root.run.id) root.ended() }
            }
        }
        onExited: {
            if (root.follows) { const a = root.follows; root.follows = null; command = a; running = true }
            else { if (root.run.id) root.run = { id: "" }; if (!root.byId(root.starting)?.app) root.starting = "" }
        }
    }
    function ended() { killer.stop(); refresh() }
    // a game started from Steam or anywhere else: look once when a game's window opens
    Connections {
        target: GameService.live ? Hyprland : null
        function onRawEvent(e) {
            if (e.name !== "openwindow") return
            const cls = String(e.data || "").split(",")[2] || ""
            if (!GameService.isGame(cls) && !/\.exe$/i.test(cls) && !root.runId && !root.starting) return
            know.restart()
            if (!watcher.running) root.follow("")
        }
    }
    // Quickshell learns a window's class and process only when asked
    Timer { id: know; interval: 120; onTriggered: if (GameService.live) Hyprland.refreshToplevels() }
    onRunIdChanged: know.restart()
    Component.onCompleted: { know.start(); cached.running = true; follow("") }

    // ── the running game's windows ──
    readonly property var myWindows: run.id ? Rules.windowsOf(run, windows, c => GameService.isGame(c)) : runApp ? windows.filter(w => "app:" + (AppCatalog.entryForClass(w.class)?.id || "") === runApp) : []
    function goTo() { const w = myWindows.find(x => x.address); if (w) Hypr.focusWindow(w.address); return !!w }
    function quit() {   // ask its windows to close; after 8 seconds ask the game itself
        const wins = myWindows.filter(w => w.address)
        wins.forEach(w => Hypr.closeWindow(w.address))
        if (run.id) { killer.target = run.id; if (wins.length) killer.restart(); else killer.triggered() }
    }
    Timer { id: killer; property string target: ""; interval: 8000; onTriggered: if (target && root.run.id === target) Quickshell.execDetached(["python3", "-I", root.tool, "stop", target]) }

    function wordsFor(g) { return !g ? "" : [Rules.ago(g.last, Date.now() / 1000), Rules.total(g.secs), Rules.sourceWord(g)].filter(Boolean).join(" · ") }
}
