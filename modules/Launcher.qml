pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.launcher
import "./launcher/WebRow.js" as WebRow
import "./launcher/LauncherCommands.js" as Commands
import "./launcher/CommandPalette.js" as Palette

// Launcher — compact keyboard-first DesktopEntries launcher + cliphist clipboard history (<= 460px wide).
// Opens via Ui.launcherOpen with mode Ui.launcherMode ("apps" | "clip").
// Apps: fuzzy match + frecency persisted in state/launcher.json, launches via DesktopEntry.execute().
// Clipboard: `cliphist list` preview (images labeled [IMG]), Enter = decode | wl-copy, Delete = cliphist delete.
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"
    readonly property string launcherStyle: (ShellState.layout && ShellState.layout.launcherStyle) || "inkform"
    readonly property bool clipMode: Ui.launcherMode === "clip"
    readonly property string toolDir: Quickshell.shellDir + "/tools"

    property string query: ""
    property int currentIndex: 0
    property alias usage: src.usage
    property alias clipEntries: src.clipEntries
    property alias emojis: src.emojis
    property alias fileRows: src.fileRows
    property alias fileBusy: src.fileBusy
    property alias transRows: src.transRows
    property alias transBusy: src.transBusy
    readonly property var fileQuery: root.clipMode ? null : Commands.parseFileQuery(root.query)
    readonly property var transQuery: root.clipMode ? null : Commands.parseTranslateQuery(root.query)
    readonly property string activeMode: Commands.activeMode(root.query, root.clipMode)

    // ── data sources (usage, emoji, clipboard, files, translate) live in launcher/LauncherSources.qml ──
    LauncherSources { id: src; launcher: root }
    LauncherProviders { id: providers; launcher: root }
    function bumpUsage(appId) { src.bumpUsage(appId) }
    function frecency(appId) { return src.frecency(appId) }
    function refreshClip() { src.refreshClip() }
    function _syncFiles() { src.syncFiles() }
    function _syncTrans() { src.syncTrans() }

    function deleteClipAt(idx) {
        if (!root.clipMode) return
        const item = root.results[idx]
        if (!item || !item.raw) return
        src.deleteRaw(item.raw)
        root.clipEntries = root.clipEntries.filter(c => c.id !== item.id)
        const nextLen = root.results.length
        if (root.currentIndex >= nextLen) root.currentIndex = Math.max(0, nextLen - 1)
        // the × that was clicked is gone with its row: hand typing back to the search field (O-LAUNCH-2)
        Qt.callLater(() => { if (win && win.searchField) win.searchField.forceActiveFocus() })
    }

    // ── Fuzzy matching (delegated to CommandPalette.js to keep Launcher.qml compact) ───────────────────
    function fuzzyScore(q, text) { return Palette.fuzzyScore(q, text) }

    readonly property var allEntries: DesktopEntries.applications ? DesktopEntries.applications.values : []

    readonly property var results: {
        const q = root.query.trim().toLowerCase()
        if (!root.clipMode) {
            const palRows = providers.rows(root.query)
            if (palRows !== null) return palRows
            if (root.fileQuery) {
                if (root.fileRows.length > 0) return root.fileRows
                return [{ smart: true, command: true, file: true, kind: root.fileBusy ? "INFO" : "WARN", name: root.fileBusy ? qsTr("Scanning files…") : qsTr("No files matched"), sub: root.fileQuery.path || root.fileQuery.term || "", value: "" }]
            }
            if (root.transQuery) {
                if (!root.transQuery.text) return [{ smart: true, command: true, kind: "INFO", name: qsTr("Type text to translate"), sub: qsTr("tr es hello world  ·  tr es:en hola"), value: "" }]
                if (root.transBusy && root.transRows.length === 0) return [{ smart: true, command: true, kind: "INFO", name: qsTr("Translating…"), sub: root.transQuery.from.toUpperCase() + " → " + root.transQuery.to.toUpperCase(), value: "" }]
                if (!root.transRows.length) return [{ smart: true, command: true, kind: "SUBMIT", name: qsTr("Press Enter to translate with Google"), sub: src.allowMyMemory ? qsTr("Retry with MyMemory if Google fails") : qsTr("Google only"), value: "" }]
                return root.transRows
            }
            const commandRows = Commands.rows(root.query, root.emojis)
            if (commandRows.length && !commandRows[0].autoCalc) return commandRows
        }
        if (root.clipMode) {
            const list = root.clipEntries || []
            if (!q) return list.slice(0, 50)
            const matched = []
            for (let i = 0; i < list.length; i++) {
                const c = list[i]
                const sc = root.fuzzyScore(q, c.text)
                if (sc >= 0) matched.push(Object.assign({}, c, { score: sc }))
            }
            matched.sort((a, b) => b.score - a.score)
            return matched.slice(0, 50)
        }

        const smartRows = (!q ? CaptureService.rows : []).map(r => ({ smart: true, kind: r.kind, name: r.text, sub: r.kind, id: "", icon: "" }))
        const list = root.allEntries || []
        const scored = []
        for (let i = 0; i < list.length; i++) {
            const e = list[i]
            if (!e || e.noDisplay) continue
            const id = String(e.id || e.name || "")
            const name = String(e.name || "")
            if (!name) continue
            const freq = root.frecency(id)
            if (!q) {
                scored.push({ entry: e, id: id, name: name, sub: String(e.genericName || e.comment || ""), icon: String(e.icon || ""), score: freq })
            } else {
                let best = root.fuzzyScore(q, name)
                const g = root.fuzzyScore(q, e.genericName || "")
                if (g > 0) best = Math.max(best, g * 0.85)
                const c = root.fuzzyScore(q, e.comment || "")
                if (c > 0) best = Math.max(best, c * 0.7)
                const idS = root.fuzzyScore(q, id)
                if (idS > 0) best = Math.max(best, idS * 0.8)
                const kw = e.keywords || []
                for (let k = 0; k < kw.length; k++) {
                    const ks = root.fuzzyScore(q, kw[k])
                    if (ks > 0) best = Math.max(best, ks * 0.75)
                }
                if (best >= 0) {
                    scored.push({ entry: e, id: id, name: name, sub: String(e.genericName || e.comment || ""), icon: String(e.icon || ""), score: best + freq * 0.4 })
                }
            }
        }
        scored.sort((a, b) => (b.score !== a.score ? b.score - a.score : a.name.localeCompare(b.name)))
        const autoCalcRows = !root.clipMode ? Commands.rows(root.query, root.emojis).filter(r => r.autoCalc) : []
        const ranked = autoCalcRows.concat(smartRows).concat(scored.slice(0, 40)).concat(providers.ambientRows(q))
        // [W] Little Zen row: first when the query looks like a URL (Enter opens it), else after the apps
        const web = WebRow.row(root.query)
        if (!web) return ranked
        return web.promoted ? [web].concat(ranked) : ranked.concat([web])
    }

    property var resumeSearch: null
    property string pendingResult: ""
    function resultKey(item) {
        return !item ? "" : item.id ? "id:" + item.id : item.path ? "path:" + item.path : item.url ? "url:" + item.url : JSON.stringify([item.kind, item.name])
    }
    function restoreSelection() {
        if (!pendingResult) return
        const index = results.findIndex(item => resultKey(item) === pendingResult)
        if (index < 0) return
        pendingResult = ""
        currentIndex = index
        if (win?.resultList) win.resultList.positionViewAtIndex(index, ListView.Contain)
    }
    onResultsChanged: if (Ui.launcherOpen) restoreSelection()
    onQueryChanged: { pendingResult = ""; currentIndex = 0 }

    function switchMode(m) {
        Ui.launcherMode = m
        root.query = ""
        root.currentIndex = 0
        if (m === "clip") root.refreshClip()
        if (win && win.searchField) win.searchField.forceActiveFocus()
    }

    function setToolMode(mode) {
        if (mode === "clip") { switchMode("clip"); return }
        if (mode === "apps") { switchMode("apps"); return }
        Ui.launcherMode = "apps"
        const presets = { files: "~/", calc: "= ", units: "# ", trans: "tr es ", emoji: ": " }
        root.query = presets[mode] || ""
        root.currentIndex = 0
        if (win && win.searchField) {
            win.searchField.forceActiveFocus()
            win.searchField.cursorPosition = root.query.length
        }
    }

    function openActiveFolder() {
        const item = root.results[root.currentIndex]
        if (!item || !item.file || !item.path) return false
        Ui.launcherOpen = false
        Quickshell.execDetached([root.toolDir + "/app-run.sh", "xdg-open", item.path])
        return true
    }

    function completeActivePath() {
        if (root.clipMode || !root.fileQuery) return false
        const item = root.results[root.currentIndex]
        if (!item || !item.file || !item.path || item.fileKind !== "dir") return false
        let next = item.path === "/" ? "/" : (item.path + "/")
        const home = Quickshell.env("HOME") || ""
        if (home && root.query.trim().indexOf("~") === 0 && next.indexOf(home + "/") === 0)
            next = "~" + next.slice(home.length)
        root.query = next
        root.currentIndex = 0
        if (win && win.searchField) {
            win.searchField.forceActiveFocus()
            win.searchField.cursorPosition = root.query.length
        }
        return true
    }

    Connections {
        target: Ui
        function onLauncherOpenChanged() {
            if (Ui.launcherOpen) { imprintRelease.stop(); root._imprintAlive = true }
            else imprintRelease.restart()
            if (!Ui.launcherOpen) {
                if (root.launcherStyle === "inkform" && !root.clipMode && root.query.trim() && !Ui.launcherLensPending)
                    root.resumeSearch = { query: root.query, key: root.resultKey(root.results[root.currentIndex]), at: Date.now() }
                else root.resumeSearch = null
                CaptureService.clearRows(); root._syncFiles(); root._syncTrans()
            }
            if (Ui.launcherOpen) {
                root.openedAt = Date.now()
                const saved = root.resumeSearch
                root.resumeSearch = null
                const resume = root.launcherStyle === "inkform" && !root.clipMode && saved && Date.now() - saved.at <= 30000
                root.query = resume ? saved.query : ""
                root.currentIndex = 0
                root.pendingResult = resume ? saved.key : ""
                root.restoreSelection()
                if (root.clipMode) root.refreshClip()
                if (win?.searchField) { win.searchField.forceActiveFocus(); win.searchField.cursorPosition = root.query.length }
            }
        }
        function onLauncherModeChanged() {
            if (Ui.launcherOpen) {
                root.query = ""
                root.currentIndex = 0
                if (Ui.launcherMode === "clip") root.refreshClip()
                if (win && win.searchField) win.searchField.forceActiveFocus()
            }
        }
    }

    function moveSelection(delta) {
        pendingResult = ""
        const len = root.results.length
        if (len <= 0) { root.currentIndex = 0; return }
        root.currentIndex = (root.currentIndex + delta + len) % len
        if (win && win.resultList) win.resultList.positionViewAtIndex(root.currentIndex, ListView.Contain)
    }

    // Alt+1 shot · Alt+2 Lens · Alt+3 Song ID. Shot and Lens close the launcher first so it is not in the
    // picture; Lens reopens it with the QR / OCR rows when the read finishes; Song ID listens in place.
    function smart(n) {
        if (root.clipMode) switchMode("apps")
        if (n === 1) { Ui.launcherOpen = false; CaptureService.shot("region", 150) }
        else if (n === 2) { LensService.openLens(); Ui.launcherOpen = false }
        else if (n === 3) { root.query = ""; CaptureService.songId() }
    }
    Connections {
        target: CaptureService
        // the still exists: open the launcher now so the image and the rows fill in together
        function onLensCaptured(path) { root.resumeSearch = null; Ui.launcherMode = "apps"; Ui.launcherOpen = true }
        // the read is done (the launcher is already open from onLensCaptured; a dismissed one stays dismissed)
        function onReadingChanged() {
            if (CaptureService.reading) return
            Ui.launcherLensPending = false
            // after the rows are assigned by CaptureService, so a dismissed read leaves nothing stale
            Qt.callLater(() => { if (!Ui.launcherOpen) CaptureService.clearRows() })
        }
    }
    // ENTER on a result row: URLs open, text is copied, GOOGLE uploads the capture and opens Lens in the browser
    // A URL handed to zen-browser is an external link, which Zen opens in Little Zen
    function openWeb(url) {
        if (!url) return
        Ui.launcherOpen = false
        Quickshell.execDetached([root.toolDir + "/app-run.sh", "zen-browser", url])
    }
    // Alt+Enter: the query goes to the web whatever row is selected
    function openWebQuery() {
        const r = root.clipMode ? null : WebRow.row(root.query)
        if (r) openWeb(r.url)
    }
    function useSmart(item) {
        if (item.kind === "SUBMIT") { src.submitTranslation(); return }
        if (item.palette) { providers.execute(item); return }
        if (item.file) {
            if (!item.path) return
            if (item.fileKind === "dir") {
                root.query = item.path === "/" ? "/" : (item.path + "/")
                root.currentIndex = 0
                if (win && win.searchField) {
                    win.searchField.forceActiveFocus()
                    win.searchField.cursorPosition = root.query.length
                }
                return
            }
            Ui.launcherOpen = false
            Quickshell.execDetached([root.toolDir + "/app-run.sh", "xdg-open", item.path])
            return
        }
        if (item.web) { openWeb(item.url); return }
        if (item.kind === "INFO" || item.kind === "WARN") return
        Ui.launcherOpen = false
        if (item.kind === "GOOGLE") CaptureService.webLens(CaptureService.lastShot)
        else if (/^(https?:\/\/|mailto:)/.test(item.name)) Quickshell.execDetached([root.toolDir + "/app-run.sh", "xdg-open", item.name])
        else Quickshell.execDetached(["wl-copy", "--", item.name])
    }
    property double openedAt: 0   // Enter in the first moment after opening is typing that ran ahead of the window (V-4)
    function launchIndex(idx) {
        if (Date.now() - root.openedAt < 350) return
        pendingResult = ""
        const item = root.results[idx]
        if (!item) return
        if (item.smart) { useSmart(item); return }
        if (root.clipMode) {
            Ui.launcherOpen = false
            Quickshell.execDetached([root.toolDir + "/clip-action.sh", "copy", String(item.id)])
            return
        }
        if (!item.entry) return
        if (win?.beginImprint) { root._imprintAlive = true; imprintRelease.restart(); win.beginImprint() }
        Ui.launcherOpen = false
        root.bumpUsage(item.id)
        // chameleon-e9o: apps start in their own scope (tools/app-run.sh), not inside chameleon.service; terminal
        // entries and entries without a parsed command keep DesktopEntry.execute()
        const cmd = item.entry.command || []
        const wd = String(item.entry.workingDirectory || "")
        try {
            if (cmd.length && !item.entry.runInTerminal) {
                let argv = [root.toolDir + "/app-run.sh"]
                if (wd) argv = argv.concat(["--dir", wd])
                Quickshell.execDetached(argv.concat(cmd))   // array form only: execDetached has no ProcessContext literal
            } else item.entry.execute()
        } catch (e) { console.warn("chameleon: launcher execute failed:", item.id, e) }
    }

    // Arm while open so a close cannot unload the window before the imprint snapshot is drawn.
    property bool _imprintAlive: false
    Timer {
        id: imprintRelease
        interval: Math.max(220, Theme.animMs(240))
        onTriggered: if (!Ui.launcherOpen) root._imprintAlive = false
    }
    readonly property var win: winLoader.item
    Loader {
        id: winLoader
        active: Ui.launcherOpen || root._imprintAlive
        sourceComponent: root.launcherStyle === "inkform" ? inkformComp : classicComp
        onLoaded: if (Ui.launcherOpen && item?.searchField) {
            root._imprintAlive = true
            item.searchField.forceActiveFocus()
            item.searchField.cursorPosition = root.query.length
            if (item.resultList) item.resultList.positionViewAtIndex(root.currentIndex, ListView.Contain)
        }
    }
    Component { id: classicComp; LauncherWindow { launcher: root } }
    Component { id: inkformComp; InkformLauncherWindow { launcher: root } }
}
