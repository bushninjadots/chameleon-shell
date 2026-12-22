pragma Singleton
import QtQuick
import Quickshell
import "state/EditJournal.js" as EJ

// EditHistory — undo and redo for the two live editors (bar edit mode and the desktop widget editor). While one is
// open, every change to what they edit becomes a step; changes less than settleMs apart (a slider drag, a held arrow
// key) are one step. A step only puts back values nothing else has changed since (EditJournal.applyEntry). Steps
// outlive DONE, so reopening the editor can still take the last edit back. SYS.CFG keeps its own history (EditSession).
Singleton {
    id: root
    readonly property bool active: Ui.editMode || WidgetLayoutService.editMode
    // the parts of each state file the editors write; anything else in those files is left alone
    readonly property var scope: ({ layout: ["bars", "corners", "cornerStyles", "moduleOverrides"],
                                    hud: ["desktopWidgets", "codingWidgets"], geometry: ["bezel"] })
    readonly property int maxSteps: 60
    readonly property int settleMs: 300
    property var undoStack: []       // [[{ file, changes }]], oldest first
    property var redoStack: []
    readonly property bool canUndo: undoStack.length > 0
    readonly property bool canRedo: redoStack.length > 0
    property string note: ""         // why the last undo / redo did nothing; "" = it worked
    signal stepped()

    property var _seen: ({})
    property bool _quiet: false

    function _pick(file) {
        const src = ShellState[file] || {}, out = {}
        for (const k of scope[file]) if (src[k] !== undefined) out[k] = src[k]
        return ShellState.clone(out)
    }
    function _look() { const s = {}; for (const f in scope) s[f] = _pick(f); _seen = s }
    function _changed() { if (active && !_quiet) settle.restart() }
    function capture() {
        settle.stop()
        const before = _seen, step = []
        _look()
        for (const f in scope) for (const e of EJ.record([], f, before[f] || {}, _seen[f])) step.push(e)
        if (!step.length) return
        undoStack = undoStack.concat([step]).slice(-maxSteps)
        redoStack = []
        note = ""
    }
    function _step(reverse) {
        if (!active) return false
        capture()
        const from = reverse ? undoStack : redoStack
        if (!from.length) { note = reverse ? qsTr("Nothing to undo") : qsTr("Nothing to redo"); return false }
        const done = []
        let error = ""
        _quiet = true
        try {
            for (const entry of from[from.length - 1]) {
                const next = ShellState.clone(ShellState[entry.file])
                const applied = EJ.applyEntry(entry, next, reverse)
                if (!applied.changes.length) continue
                const refused = ShellState.applyHistoryDomain(entry.file, next)
                if (refused) error = refused; else done.push(applied)
            }
        } finally { _quiet = false }
        const rest = error && !done.length ? from : from.slice(0, -1)     // refused outright: keep the step, it can be tried again
        if (reverse) { undoStack = rest; if (done.length) redoStack = redoStack.concat([done]) }
        else { redoStack = rest; if (done.length) undoStack = undoStack.concat([done]) }
        note = error || (done.length ? "" : qsTr("Changed elsewhere since, left as it is"))
        _look()
        stepped()
        return done.length > 0
    }
    function undo() { return _step(true) }
    function redo() { return _step(false) }
    // Ctrl+Z, Ctrl+Shift+Z and Ctrl+Y, for either editor's key handler; true when the key was one of them
    function handleKey(event) {
        if (!(event.modifiers & Qt.ControlModifier)) return false
        const shift = Boolean(event.modifiers & Qt.ShiftModifier)
        if (event.key === Qt.Key_Z) { if (shift) redo(); else undo() }
        else if (event.key === Qt.Key_Y) redo()
        else return false
        event.accepted = true
        return true
    }

    onActiveChanged: { note = ""; if (active) { settle.stop(); _look() } else capture() }   // closing keeps the last change
    Component.onCompleted: if (active) _look()
    Timer { id: settle; interval: root.settleMs; onTriggered: root.capture() }
    Connections {
        target: ShellState
        function onLayoutChanged() { root._changed() }
        function onHudChanged() { root._changed() }
        function onGeometryChanged() { root._changed() }
    }
}
