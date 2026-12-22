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
        undoStack = EJ.trimHistory(undoStack.concat(entries)); redoStack = []
        queueHistorySave()
    }
    function step(reverse) {
        if (!active || !historyLoaded || host.pendingWrites) return "Wait for settings to finish saving"
        const from = reverse ? undoStack : redoStack
        if (!from.length) return "No history available"
        const entry = from[from.length - 1]
        const before = host.clone(host[entry.file]), next = host.clone(before)
        const applied = EJ.applyEntry(entry, next, reverse)
        if (!applied.changes.length) return "History conflicts with newer settings; nothing changed"
        _quiet = true
        let err
        try { err = host.applyHistoryDomain(entry.file, next) } finally { _quiet = false }
        if (err) return err
        journal = EJ.record(journal, entry.file, before, next)
        if (reverse) { undoStack = from.slice(0, -1); redoStack = EJ.trimHistory(redoStack.concat([applied])) }
        else { redoStack = from.slice(0, -1); undoStack = EJ.trimHistory(undoStack.concat([applied])) }
        queueHistorySave(); return applied.changes.length < entry.changes.length ? "Applied matching values; newer values preserved" : ""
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
