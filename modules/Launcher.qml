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
    readonly property bool clipMode: Ui.launcherMode === "clip"
    readonly property string toolDir: Quickshell.shellDir + "/tools"

    property string query: ""
    property int currentIndex: 0
    property var usage: ({})
    property var clipEntries: []               // [{ id, raw, text, isImage, imgMeta }]
    property var emojis: []                    // modules/launcher/emojis.json, loaded once

    // ── Usage / frecency persistence (state/launcher.json) ──────────────────────────────────────────
    FileView {
        id: usageFile
        path: Quickshell.shellDir + "/state/launcher.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (parsed && typeof parsed === "object") root.usage = parsed
            } catch (e) {}
        }
    }

    FileView {
        id: emojiFile
        path: Quickshell.shellDir + "/modules/launcher/emojis.json"
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (Array.isArray(parsed)) root.emojis = parsed
            } catch (e) {}
        }
    }

    function bumpUsage(appId) {
        if (!appId) return
        const next = ShellState.clone(root.usage || {})
        const prev = next[appId] || { count: 0, last: 0 }
        next[appId] = { count: (prev.count || 0) + 1, last: Date.now() }
        root.usage = next
        usageFile.setText(JSON.stringify(next, null, 2) + "\n")
    }

    function frecency(appId) {
        const e = (root.usage || {})[appId]
        if (!e) return 0
        const days = Math.max(0, (Date.now() - (e.last || 0)) / 86400000)
        return Math.log2(1 + (e.count || 0)) * 25 + (days < 1 ? 40 : days < 7 ? 20 : 0)
    }

    // ── Clipboard history via cliphist ──────────────────────────────────────────────────────────────
    function refreshClip() {
        if (!clipListProc.running) clipListProc.running = true
    }

    Process {
        id: clipListProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const out = []
                for (let i = 0; i < lines.length && out.length < 150; i++) {
                    const raw = lines[i]
                    if (!raw) continue
                    const tab = raw.indexOf("\t")
                    if (tab <= 0) continue
                    const id = raw.slice(0, tab)
                    const preview = raw.slice(tab + 1)
                    const binMatch = preview.match(/^\[\[\s*binary data\s+(.*?)\s*\]\]$/i)
                    out.push({
                        id: id,
                        raw: raw,
                        text: binMatch ? ("IMAGE · " + binMatch[1]) : preview,
                        isImage: !!binMatch,
                        imgMeta: binMatch ? binMatch[1] : ""
                    })
                }
                root.clipEntries = out
            }
        }
    }

    Process { id: clipDeleteProc }

    function deleteClipAt(idx) {
        if (!root.clipMode) return
        const item = root.results[idx]
        if (!item || !item.raw) return
        clipDeleteProc.running = false
        clipDeleteProc.command = [root.toolDir + "/clip-action.sh", "delete", String(item.raw)]
        clipDeleteProc.running = true
        root.clipEntries = root.clipEntries.filter(c => c.id !== item.id)
        const nextLen = root.results.length
        if (root.currentIndex >= nextLen) root.currentIndex = Math.max(0, nextLen - 1)
    }

    // ── Fuzzy matching (exact > prefix > word-boundary > subsequence) ───────────────────────────────
    function fuzzyScore(q, text) {
        if (!text) return -1
        const s = String(text).toLowerCase()
        if (s === q) return 1000
        if (s.indexOf(q) === 0) return 800 - Math.min(80, s.length - q.length)
        const idx = s.indexOf(q)
        if (idx > 0) return (/[\s\-_.]/.test(s[idx - 1]) ? 650 : 450) - Math.min(80, idx)
        let qi = 0
        let score = 0
        let last = -2
        for (let i = 0; i < s.length && qi < q.length; i++) {
            if (s[i] === q[qi]) {
                if (i === last + 1) score += 18
                else if (i === 0 || /[\s\-_.]/.test(s[i - 1])) score += 14
                else score += 4
                last = i
                qi++
            }
        }
        return qi === q.length ? (180 + score - Math.min(60, s.length)) : -1
    }

    readonly property var allEntries: DesktopEntries.applications ? DesktopEntries.applications.values : []

    readonly property var results: {
        const q = root.query.trim().toLowerCase()
        if (!root.clipMode) {
            const commandRows = Commands.rows(root.query, root.emojis)
            if (commandRows.length) return commandRows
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
        const ranked = smartRows.concat(scored.slice(0, 40))
        // [W] Little Zen row: first when the query looks like a URL (Enter opens it), else after the apps
        const web = WebRow.row(root.query)
        if (!web) return ranked
        return web.promoted ? [web].concat(ranked) : ranked.concat([web])
    }

    onQueryChanged: currentIndex = 0

    function switchMode(m) {
        Ui.launcherMode = m
        root.query = ""
        root.currentIndex = 0
        if (m === "clip") root.refreshClip()
        win.searchField.forceActiveFocus()
    }

    Connections {
        target: Ui
        function onLauncherOpenChanged() {
            if (!Ui.launcherOpen) CaptureService.clearRows()
            if (Ui.launcherOpen) {
                root.query = ""
                root.currentIndex = 0
                if (Ui.launcherMode === "clip") root.refreshClip()
                win.searchField.forceActiveFocus()
            }
        }
        function onLauncherModeChanged() {
            if (Ui.launcherOpen) {
                root.query = ""
                root.currentIndex = 0
                if (Ui.launcherMode === "clip") root.refreshClip()
                win.searchField.forceActiveFocus()
            }
        }
    }

    function moveSelection(delta) {
        const len = root.results.length
        if (len <= 0) { root.currentIndex = 0; return }
        root.currentIndex = (root.currentIndex + delta + len) % len
        win.resultList.positionViewAtIndex(root.currentIndex, ListView.Contain)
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
        function onLensCaptured(path) { Ui.launcherMode = "apps"; Ui.launcherOpen = true }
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
        if (item.web) { openWeb(item.url); return }
        if (item.kind === "INFO" || item.kind === "WARN") return
        Ui.launcherOpen = false
        if (item.kind === "GOOGLE") CaptureService.webLens(CaptureService.lastShot)
        else if (/^(https?:\/\/|mailto:)/.test(item.name)) Quickshell.execDetached([root.toolDir + "/app-run.sh", "xdg-open", item.name])
        else Quickshell.execDetached(["wl-copy", "--", item.name])
    }

    function launchIndex(idx) {
        const item = root.results[idx]
        if (!item) return
        if (item.smart) { useSmart(item); return }
        if (root.clipMode) {
            Ui.launcherOpen = false
            Quickshell.execDetached([root.toolDir + "/clip-action.sh", "copy", String(item.id)])
            return
        }
        if (!item.entry) return
        root.bumpUsage(item.id)
        Ui.launcherOpen = false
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

    LauncherWindow { id: win; launcher: root }
}
