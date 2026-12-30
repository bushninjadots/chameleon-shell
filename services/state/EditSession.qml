import QtQuick
import Quickshell.Io
import "EditJournal.js" as EJ

// EditSession — records every change to the five state domains while a SYS.CFG session is open (whoever writes:
// cards, the bar editor, presets, the 10 s auto-revert), except writes the host marks external (IPC set/unset).
// revert() undoes the session's own values that nothing changed since. Owned by ShellState (host).
QtObject {
    id: session
    required property var host
    readonly property var domains: ["theme", "geometry", "layout", "hud", "hypr"]
    property bool active: false
    property bool external: false
    property bool _quiet: false
    property var journal: []
    property var undoStack: []
    property var redoStack: []
    property bool historyLoaded: false
    property bool historyDirty: false
    property bool historySaving: false
    property string _historyOnDisk: ""
    property string historyError: ""
    readonly property int undoCount: undoStack.length
    readonly property int redoCount: redoStack.length
    property FileView historyFile: FileView {
        path: session.host.safeMode ? "" : session.host.dir + "/edit-history.json"
        preload: false; blockAllReads: true; atomicWrites: true; printErrors: false
        onSaved: { session._historyOnDisk = text(); session.historySaving = false; session.historyError = ""; if (session.historyDirty) historyTimer.restart() }
        onSaveFailed: error => { session.historySaving = false; session.historyDirty = true; session.historyError = String(error) }
    }
    property Timer historyTimer: Timer { interval: 300; onTriggered: session.saveHistory() }
    function loadHistory() {
        if (historyLoaded || host.safeMode) return
        historyFile.reload()
        _historyOnDisk = historyFile.text()
        const h = EJ.decodeHistory(_historyOnDisk, domains)
        undoStack = h.undo; redoStack = h.redo; historyLoaded = true
    }
    function queueHistorySave() {
        if (!historyLoaded || host.safeMode) return
        historyDirty = true; historyTimer.restart()
    }
    function saveHistory() {
        if (!historyDirty || historySaving || host.safeMode) return
        historyDirty = false
        const out = JSON.stringify({version: 1, undo: undoStack, redo: redoStack}) + "\n"
        if (out === _historyOnDisk) { historyError = ""; return }   // FileView emits no saved() for text it already holds
        historySaving = true
        historyFile.setText(out === historyFile.text() ? out + "\n" : out)
    }
    function remember(d, before, after) {
        if (!historyLoaded) return
        const entries = EJ.record([], d, before, after)
        if (!entries.length) return
        entries[0].at = Date.now()          // so that one pull of a slider can be one knot on the thread (modules/apart)
        undoStack = EJ.trimHistory(undoStack.concat(entries)); redoStack = []
        queueHistorySave()
    }
    // n steps back (reverse) or forward in one go: each domain is written once
    function step(reverse, n) {
        if (!active || !historyLoaded || host.pendingWrites) return "Wait for settings to finish saving"
        let from = reverse ? undoStack : redoStack, to = reverse ? redoStack : undoStack
        if (!from.length) return "No history available"
        const before = {}, next = {}
        let done = 0, partly = false
        for (; done < Math.max(1, n || 1) && from.length; done++) {
            const entry = from[from.length - 1], f = entry.file
            if (!next[f]) { before[f] = host.clone(host[f]); next[f] = host.clone(before[f]) }
            const applied = EJ.applyEntry(entry, next[f], reverse)
            if (!applied.changes.length) break
            if (entry.at) applied.at = entry.at
            partly = partly || applied.changes.length < entry.changes.length
            from = from.slice(0, -1); to = to.concat([applied])
        }
        if (!done) return "History conflicts with newer settings; nothing changed"
        _quiet = true
        let err = ""
        try { for (const f in next) { err = host.applyHistoryDomain(f, next[f]); if (err) break } } finally { _quiet = false }
        if (err) {                          // all of it or nothing: put back what was written before the one that failed
            _quiet = true
            try { for (const f in next) if (JSON.stringify(host[f]) !== JSON.stringify(before[f])) host.applyHistoryDomain(f, before[f]) } finally { _quiet = false }
            return err
        }
        for (const f in next) journal = EJ.record(journal, f, before[f], next[f])
        to = EJ.trimHistory(to)
        undoStack = reverse ? from : to; redoStack = reverse ? to : from
        queueHistorySave(); return partly ? "Applied matching values; newer values preserved" : ""
    }
    property var _shadow: ({})
    readonly property int count: EJ.size(journal)

    function _snap() { const s = {}; for (const d of domains) s[d] = host.clone(host[d]); _shadow = s }
    function begin() { loadHistory(); journal = []; _snap(); active = true }
    function end() { saveHistory(); active = false; journal = []; _shadow = ({}) }
    function track(d) {
        if (!active) return
        const now = host.clone(host[d])
        if (!external && !_quiet) {
            journal = EJ.record(journal, d, _shadow[d], now)
            if (host.allDomainsReady && !host.safeMode) remember(d, _shadow[d], now)
        }
        const s = Object.assign({}, _shadow); s[d] = now; _shadow = s
    }
    // returns the files it changed
    function revert() {
        if (!active || !journal.length) return []
        const live = {}
        for (const d of domains) live[d] = host.clone(host[d])
        const files = EJ.revert(journal, live)
        _quiet = true
        for (const f of files) {
            const before = host.clone(host[f])
            host[f] = live[f]; host.scheduleSave(f); remember(f, before, live[f])
        }
        _quiet = false
        journal = []
        _snap()
        return files
    }

    property Connections _watch: Connections {
        target: session.host
        function onThemeChanged() { session.track("theme") }
        function onGeometryChanged() { session.track("geometry") }
        function onLayoutChanged() { session.track("layout") }
        function onHudChanged() { session.track("hud") }
        function onHyprChanged() { session.track("hypr") }
    }
}
