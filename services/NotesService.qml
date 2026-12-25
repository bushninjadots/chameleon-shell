pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "notes"
import "notes/NotesLogic.js" as N
import "notes/NotesRepeat.js" as R
import "notes/NotesPhrase.js" as Ph

// NotesService — the notes store (~/.local/state/chameleon/notes.json; CHAMELEON_STATE_DIR overrides the folder for QA
// copies): scratch lines, to-dos and notes, capped at 500 (NotesLogic.withCap: never drops a to-do or note). Plain dated
// lines from capture() go to TimeService (time.json). Data safety: nothing is written before notes.json has loaded, and
// a file that is unreadable or not valid JSON is never overwritten (saveError says so; edits stay in memory). Reminders:
// one one-shot Timer aimed at the next due item; its toast offers Done and Snooze 10 min (ReminderToast: notify-send -A,
// one waiting process per reminder), falling back to the plain toast like TimeService._notify. The Notes Side scratchpad
// (padText/setPad/flushPad) lives in notes-pad.txt beside it: its own file, so a corrupt notes.json never touches it;
// a missing pad file is seeded once from the scratch lines (_seedPad).
Singleton {
    id: root

    readonly property int cap: 500
    readonly property string stateDir: Quickshell.env("CHAMELEON_STATE_DIR") || ((Quickshell.env("HOME") || "") + "/.local/state/chameleon")
    property var items: []
    readonly property int openTodos: N.openTodoCount(items)
    property string saveError: ""
    // { "yyyy-MM-dd": true } for every day with a dated item here or a TimeService note (same shape as TimeService.noteDays)
    readonly property var days: {
        const out = Object.assign({}, TimeService.noteDays)
        N.itemDays(items).forEach(d => out[d] = true)
        return out
    }
    // the Notes Side scratchpad: one plain-text area in its own file (notes-pad.txt), independent of notes.json
    property string padText: ""
    property string padError: ""             // "SCRATCH NOT SAVING": the pad file is unreadable or a write failed (the panel shows [!])
    property bool _padLoaded: false
    property bool _padWriting: false; property bool _notesWriting: false   // a write is in flight: the next waits for its saved()
    property bool _padDirty: false           // text not yet written (typed before the load, or a write that failed)
    property bool _padBlocked: false         // notes-pad.txt exists but could not be read: never overwrite it
    property string _padLastWritten: ""      // our last confirmed write: its change echo is not an outside edit
    property string _padPendingWritten: ""   // in-flight write awaiting onSaved before promoting to _padLastWritten
    property bool _padMissing: false         // notes-pad.txt did not exist at load: seed it once (_seedPad)
    property bool _loaded: false
    property bool _blocked: false            // notes.json exists but could not be read or parsed: never overwrite it
    property bool _full: false               // the last mutation was refused by the cap (saveError = NOTES FULL)
    property bool _dirty: false              // edits not yet written (made before the load, or a write that failed)
    property bool _dirReady: false
    property bool _closing: false            // flushNow() ran: the shell is going, every write is synchronous
    property string _lastWritten: ""         // the text of our last confirmed write: its change echo is not an outside edit
    property string _pendingWritten: ""      // in-flight write awaiting onSaved before promoting to _lastWritten
    property var _advanced: ({})             // each repeating to-do's last advance (NotesRepeat.logAdvance): undo + a 2nd tick ignored

    // the scratchpad text from the editor: shown at once, written ~600 ms after the last keystroke, on flushPad() and on teardown
    function setPad(text) {
        const t = String(text === undefined || text === null ? "" : text)
        if (t === padText) return
        padText = t
        _padDirty = true
        if (_closing) _savePad()
        else if (_padLoaded) padTimer.restart()
    }

    function flushPad() { padTimer.stop(); _savePad() }

    function _savePad() {
        if (!_padLoaded || !_padDirty || _padBlocked || _padWriting) return
        if (!_dirReady) { if (!mkdirProc.running) mkdirProc.running = true; return }
        _padDirty = false
        if (padText === _padLastWritten) return   // FileView emits no saved() for an identical write: _padWriting would stick
        _padPendingWritten = padText
        _padWriting = true
        padFile.setText(_padPendingWritten)
    }

    // first run of the scratchpad (notes-pad.txt missing): it starts with notes.json's scratch lines, oldest first (NotesLogic.
    // padSeed), written at once; the file is the marker. Waits for both files; unreadable notes.json / no lines: no seed.
    function _seedPad() {
        if (!_padMissing || !_padLoaded || !_loaded || _blocked || _padBlocked) return
        _padMissing = false
        const seed = N.padSeed(items)
        if (seed === "") return
        padText = padText === "" ? seed : seed + "\n" + padText   // typed before the load goes after it
        _padDirty = true
        Qt.callLater(_savePad)   // not inside padFile's own load callback: FileView would drop the write's echo
    }

    function ofKind(kind) { return N.ofKind(items, kind) }
    function onDay(day) { return N.onDay(items, day) }
    function _id() { return "n_" + Date.now() + "_" + Math.floor(Math.random() * 1000) }

    // every mutation lands here: sorted, capped; over the cap with nothing prunable the old list stays (NOTES FULL); one
    // that does not grow the list is never refused. An unreadable notes.json refuses all (false): nothing looks saved falsely.
    function _commit(next) {
        if (_loaded && _blocked) return false
        const capped = N.commitList(items, N.sortItems(next), cap)
        if (!capped.ok) { _full = true; saveError = qsTr("NOTES FULL"); return false }
        items = capped.items
        if (_full) { _full = false; saveError = "" }
        _dirty = true
        if (_closing) _save()
        else if (_loaded) saveTimer.restart()
        return true
    }

    // "text @fri 14:30" etc. (NotesLogic.parseCapture) -> { ok, message }; mode "line" | "todo" | "note"; "jot" | "jot-todo": plain words (NotesPhrase.read)
    function capture(text, mode, src) {
        const p = String(mode).indexOf("jot") === 0 ? Ph.read(text, mode === "jot-todo", Date.now()) : N.parseCapture(text, mode, Date.now())
        if (!p.ok) return { ok: false, message: p.hint }
        const when = p.day ? qsTr("SAVED FOR %1").arg(N.dayLabel(p.day) + (p.clock ? " " + p.clock : "") + (p.repeat ? " · " + R.repeatLabel(p.repeat) : "")) : ""
        if (p.kind === "scratch" && p.day) {
            // time.json is capped: a new day note there would push the oldest out, so refuse instead
            if (N.dayNotesFull(TimeService.notes.length)) return { ok: false, message: "[!] " + qsTr("DAY NOTES FULL") }
            if (!TimeService.addNote(p.day, p.text, p.clock))
                return { ok: false, message: "[!] " + (p.clock ? qsTr("DAY NOTE NOT SAVED") : qsTr("NOT SAVED: CHECK THE TIME (HH:MM)")) }
            return { ok: true, id: "", message: when }
        }
        const id = add(p.kind, p.text, p.day, p.remindAt, src, p.repeatFields)
        if (id === "") return { ok: false, message: "[!] " + saveError }
        return { ok: true, id: id, message: when || qsTr("SAVED · %1").arg(p.kind.toUpperCase()) }
    }

    // -> the new id, or "" (empty or full). src: a window tag (NotesLogic.cleanSrc); extra: parseCapture's repeatFields
    function add(kind, text, day, remindAt, src, extra) {
        const now = Date.now()
        const item = N.normalize([Object.assign({}, extra, { id: _id(), kind: kind, text: String(text || "").trim(), day: day, remindAt: remindAt, src: src, createdAt: now, updatedAt: now })])[0]
        if (!item) return ""
        return _commit(items.concat([item])) ? item.id : ""
    }

    // focus the window a tag points at, if it is still in Hypr.clients -> true; false (nothing dispatched) when it is gone
    function focusSrc(src) {
        const s = N.cleanSrc({ address: src && src.addr, class: src && src.app, title: src && src.title })
        if (!s || !(Hypr.clients || []).some(c => c.address === s.addr)) return false
        const sel = "address:" + s.addr
        Hyprland.dispatch(Hypr.lua ? "hl.dsp.focus({ window = " + JSON.stringify(sel) + " })" : "focuswindow " + sel)
        return true
    }

    // patch: any of text, body, kind, day, remindAt, done, pinned, src (a window tag, or null to clear); an edit that empties both text and body is ignored.
    // Only a text/body edit moves the item up (updatedAt): a tick, pin or kind change keeps the list order.
    function update(id, patch) {
        const clean = N.applyPatch(items.find(n => n.id === id), patch, Date.now())
        if (!clean) return false   // gone, empty or unchanged
        return _commit(items.map(n => n.id === id ? clean : n))
    }

    // a repeating to-do moves on instead (NotesLogic.donePatch; undoAdvance takes it back); a 2nd tick within 5 s is ignored
    function toggleDone(id) { const n = items.find(x => x.id === id), t = Date.now(); return !!n && !R.recentAdvance(_advanced, n, t) && _apply(n, n.done ? { done: false } : N.donePatch(n, t), t) }
    function _apply(n, patch, t) { if (!patch || !update(n.id, patch)) return false; if (patch.day !== undefined) _advanced = R.logAdvance(_advanced, n, patch, t); return true }
    function undoAdvance(id) { const n = items.find(x => x.id === id), p = R.undoPatch(_advanced, n); if (!p || !update(id, p)) return false; _advanced = R.dropAdvance(_advanced, id); return true }
    function togglePin(id) { const n = items.find(x => x.id === id); return n ? update(id, { pinned: !n.pinned }) : false }
    function setKind(id, kind) { return update(id, { kind: kind }) }
    function remove(id) { return items.some(n => n.id === id) ? _commit(items.filter(n => n.id !== id)) : false }
    // put a removed item back whole, id and timestamps (the undo of remove) -> false: already there, no usable id, refused
    function restore(item) {
        const n = item && N.normalize([item])[0]
        if (!n || n.id !== item.id || items.some(x => x.id === n.id)) return false
        return _commit(items.concat([n]))
    }
    // ── reminders ──
    function _fireDue() {
        if (!_loaded) return
        const due = N.dueReminders(items, Date.now())
        if (!due.length) return
        due.forEach(n => _notify(n))
        items = N.markFired(items, due.map(n => n.id))   // no new item: the cap cannot refuse this
        _dirty = true
        saveTimer.restart()
    }
    function _notify(n) {
        toastComp.createObject(root, { itemId: n.id, occAt: n.remindAt, itemText: n.text, title: N.reminderTitle(n, qsTr("Reminder")),
            doneLabel: qsTr("Done"), snoozeLabel: qsTr("Snooze 10 min") })
    }
    // a toast button: Done ticks the item (a repeating one moves on), Snooze re-arms it 10 min on; a refusal says so in a
    // short toast. Gone, or a repeating to-do moved on since the toast fired (occAt): nothing (no skip, no stale re-arm).
    function _answer(id, action, toast) {
        const n = items.find(x => x.id === id), t = Date.now()
        if (!n || R.staleAnswer(n, toast.occAt) || (action === "done" && R.recentAdvance(_advanced, n, t))) return
        const patch = action === "done" ? N.donePatch(n, t) : action === "snooze" ? N.snoozePatch(n, t) : null
        if (patch && !_apply(n, patch, t)) toast.say("[!] " + (saveError || qsTr("NOT SAVED")))
    }

    Component { id: toastComp; ReminderToast { id: t; property double occAt: 0; onAnswered: (iid, action) => root._answer(iid, action, t) } }
    function _aim() {
        const t = Date.now()
        const next = N.dueReminders(items, t).length ? { at: t } : N.nextReminder(items, t)
        if (!_loaded || !next) { reminderShot.stop(); return }
        reminderShot.interval = Math.max(200, Math.min(60000, next.at - t))   // timers stand still during sleep: look every minute
        reminderShot.restart()
    }
    onItemsChanged: _aim()
    Timer { id: reminderShot; repeat: false; onTriggered: { root._fireDue(); root._aim() } }
    // ── persistence ──
    Timer { id: saveTimer; interval: 120; onTriggered: root._save() }
    Connections { target: Qt.application; function onAboutToQuit() { root.flushNow() } }
    function _save() {
        if (!_loaded || !_dirty || _notesWriting) return
        if (_blocked) { saveError = qsTr("NOTES FILE UNREADABLE · NOT SAVING"); return }
        if (!_dirReady) { if (!mkdirProc.running) mkdirProc.running = true; return }
        _dirty = false
        const out = JSON.stringify({ version: 1, notes: items }, null, 2) + "\n"
        if (out === _lastWritten) return   // FileView emits no saved() for an identical write: _notesWriting would stick
        _pendingWritten = out
        _notesWriting = true
        notesFile.setText(_pendingWritten)
    }
    // teardown (quit, reload): shell.qml's root calls this from its Component.onDestruction (a Singleton's own never runs).
    // Pending edits are written now, synchronously, and every later commit too. A SIGKILL skips this: ≤ 200 ms of edits lost.
    function flushNow() {
        _closing = true
        notesFile.blockWrites = true; padFile.blockWrites = true
        // settle an in-flight write first: its saved() can arrive after this returns, and _save()/_savePad() would skip the last edit
        if (_notesWriting) { notesFile.waitForJob(); _lastWritten = _pendingWritten || _lastWritten; _pendingWritten = ""; _notesWriting = false }
        if (_padWriting) { padFile.waitForJob(); _padLastWritten = _padPendingWritten || _padLastWritten; _padPendingWritten = ""; _padWriting = false }
        saveTimer.stop()
        _save()
        flushPad()
    }
    // notes.json -> items | null (not valid: never overwrite it)
    function _parse(raw) {
        try {
            const j = raw.trim() === "" ? {} : JSON.parse(raw)
            if (j && typeof j === "object" && !Array.isArray(j) && (j.notes === undefined || Array.isArray(j.notes))) {
                const list = N.normalize(j.notes)
                const rawIds = {}
                ;(j.notes || []).forEach(n => { if (n && typeof n.id === "string") rawIds[n.id] = (rawIds[n.id] || 0) + 1 })
                // an id normalize() had to make (missing or duplicate): write it back so it stays the same
                return { list: list, repaired: list.some(n => rawIds[n.id] !== 1) }
            }
        } catch (e) {}
        return null
    }
    // notes.json changed on disk after the load (another shell, an editor, a sync): take it unless we have edits not
    // yet written; then ours win (the next save overwrites it). Reminders we already fired stay fired.
    function _external() {
        const raw = notesFile.text()
        if (raw === _lastWritten || (_notesWriting && raw === _pendingWritten)) return   // our own write echoing back
        const p = _parse(raw)
        if (!p) { _blocked = true; saveError = qsTr("NOTES FILE UNREADABLE · NOT SAVING"); return }
        if (_blocked) { _blocked = false; saveError = "" }
        if (_dirty || _notesWriting) { console.log("NotesService: notes.json changed on disk while edits are pending; keeping ours"); saveTimer.restart(); return }
        _lastWritten = raw
        const kept = N.keepFired(p.list, items)
        const keptChanged = kept.some((n, i) => n.fired !== p.list[i].fired)
        items = N.sortItems(kept)
        if (p.repaired || keptChanged) { _dirty = true; saveTimer.restart() }
        _fireDue()
    }
    function _finishLoad() {
        _loaded = true
        _aim()
        if (_dirty) saveTimer.restart()
        _seedPad()
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.stateDir]
        onExited: code => {
            if (code === 0) { root._dirReady = true; root._save(); root._savePad() }
            else { root.saveError = qsTr("NOTES FOLDER COULD NOT BE CREATED"); root.padError = qsTr("SCRATCH NOT SAVING") }
        }
    }
    Timer { id: padTimer; interval: 600; onTriggered: root._savePad() }
    // the folder is made at start (first run): a teardown write is synchronous and has no time to wait for a mkdir
    Component.onCompleted: mkdirProc.running = true

    FileView {
        id: padFile
        path: root.stateDir + "/notes-pad.txt"
        preload: true
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: if (root._padLoaded) reload()
        onLoaded: {
            const raw = text()
            if (root._padLoaded) {
                if (raw === root._padLastWritten || (root._padPendingWritten !== "" && raw === root._padPendingWritten)) return
                if (root._padBlocked) { root._padBlocked = false; root.padError = "" }
                if (root._padDirty || root._padWriting) { padTimer.restart(); return }        // ours win until written
                root._padLastWritten = raw
                root.padText = raw
                return
            }
            root._padLoaded = true
            if (root._padDirty) {   // typed before the load: the file's text stays, the typed text goes after it
                if (raw !== "") root.padText = raw + (raw.endsWith("\n") ? "" : "\n") + root.padText
                padTimer.restart()
                return
            }
            root._padLastWritten = raw
            root.padText = raw
        }
        onLoadFailed: error => {
            // a missing file is an empty pad; anything else (permissions, not a file) must not be overwritten
            if (error !== FileViewError.FileNotFound) { root._padBlocked = true; root.padError = qsTr("SCRATCH NOT SAVING") }
            else root._padMissing = true
            root._padLoaded = true
            if (root._padDirty) padTimer.restart()
            root._seedPad()
        }
        onSaved: {
            root._padLastWritten = root._padPendingWritten; root._padPendingWritten = ""; root._padWriting = false
            if (!root._padBlocked) root.padError = ""
            if (root._padDirty && !root._closing && !root._padBlocked) Qt.callLater(root._savePad)   // an edit or flush arrived mid-write: write it now
        }
        onSaveFailed: { root._padWriting = false; root._padPendingWritten = ""; root._padDirty = true; root.padError = qsTr("SCRATCH NOT SAVING") }
    }
    FileView {
        id: notesFile
        path: root.stateDir + "/notes.json"
        preload: true
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: if (root._loaded) reload()
        onLoaded: {
            if (root._loaded) { root._external(); return }
            root._dirReady = true
            const raw = text()
            const p = root._parse(raw)
            if (p === null) { root._blocked = true; root.saveError = qsTr("NOTES FILE UNREADABLE · NOT SAVING"); root._finishLoad(); return }
            // items added before the file loaded are kept beside it (still dirty, written next); over the cap only done
            // scratch lines are pruned, never a to-do or note. An id the file lacked is repaired and written back.
            const ids = {}
            p.list.forEach(n => ids[n.id] = true)
            const early = root.items.filter(n => !ids[n.id])
            const merged = N.sortItems(p.list.concat(early))
            root.items = N.pruneToCap(merged, root.cap)
            root._lastWritten = raw
            if (p.repaired || early.length || root.items.length !== merged.length) root._dirty = true
            root._finishLoad()
            root._fireDue()   // anything that came due while the shell was off
        }
        onLoadFailed: error => {
            // a missing file is an empty store; anything else (permissions, not a file) must not be overwritten
            if (error !== FileViewError.FileNotFound) { root._blocked = true; root.saveError = qsTr("NOTES FILE UNREADABLE · NOT SAVING") }
            root._finishLoad()
        }
        onSaved: {
            root._lastWritten = root._pendingWritten; root._pendingWritten = ""; root._notesWriting = false
            if (!root._full && !root._blocked) root.saveError = ""
            if (root._dirty && !root._closing && !root._blocked) Qt.callLater(root._save)   // an edit or flush arrived mid-write: write it now
        }
        onSaveFailed: { root._notesWriting = false; root._pendingWritten = ""; root._dirty = true; root.saveError = qsTr("NOTES NOT SAVED · EDIT TO RETRY") }
    }
}
