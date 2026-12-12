pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "notes/NotesLogic.js" as N

// NotesService — the notes store (~/.local/state/chameleon/notes.json; CHAMELEON_STATE_DIR overrides the folder for QA
// copies): scratch lines, to-dos and notes, capped at 500 (NotesLogic.withCap: never drops a to-do or note). Plain dated
// lines from capture() go to TimeService (time.json). Data safety: nothing is written before notes.json has loaded, and
// a file that is unreadable or not valid JSON is never overwritten (saveError says so; edits stay in memory). Reminders:
// one one-shot Timer aimed at the next due item, notifying like TimeService._notify.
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
    property bool _loaded: false
    property bool _blocked: false            // notes.json exists but could not be read or parsed: never overwrite it
    property bool _full: false               // the last mutation was refused by the cap (saveError = NOTES FULL)
    property bool _dirty: false              // edits not yet written (made before the load, or a write that failed)
    property bool _dirReady: false

    function ofKind(kind) { return N.ofKind(items, kind) }
    function onDay(day) { return N.onDay(items, day) }

    function _id() { return "n_" + Date.now() + "_" + Math.floor(Math.random() * 1000) }

    // every mutation lands here: sorted, capped; over the cap with nothing prunable the old list stays (NOTES FULL).
    // After an unreadable notes.json loaded, mutations are refused (false): nothing may look saved that never will be.
    function _commit(next) {
        if (_loaded && _blocked) return false
        const capped = N.withCap(N.sortItems(next), cap)
        if (!capped.ok) { _full = true; saveError = qsTr("NOTES FULL"); return false }
        items = capped.items
        if (_full) { _full = false; saveError = "" }
        _dirty = true
        if (_loaded) saveTimer.restart()
        return true
    }

    // "text @fri 14:30" etc. (NotesLogic.parseCapture) -> { ok, message }; mode "line" | "todo" | "note"
    function capture(text, mode) {
        const p = N.parseCapture(text, mode, Date.now())
        if (!p.ok) return { ok: false, message: p.hint }
        const when = p.day ? qsTr("SAVED FOR %1").arg(N.dayLabel(p.day) + (p.clock ? " " + p.clock : "")) : ""
        if (p.kind === "scratch" && p.day) {
            if (!TimeService.addNote(p.day, p.text, p.clock)) return { ok: false, message: "[!] " + qsTr("NOT SAVED: CHECK THE TIME (HH:MM)") }
            return { ok: true, message: when }
        }
        if (add(p.kind, p.text, p.day, p.remindAt) === "") return { ok: false, message: "[!] " + saveError }
        return { ok: true, message: when || qsTr("SAVED · %1").arg(p.kind.toUpperCase()) }
    }

    // -> the new id, or "" (empty text or the store is full)
    function add(kind, text, day, remindAt) {
        const now = Date.now()
        const item = N.normalize([{ id: _id(), kind: kind, text: String(text || "").trim(), day: day, remindAt: remindAt, createdAt: now, updatedAt: now }])[0]
        if (!item) return ""
        return _commit(items.concat([item])) ? item.id : ""
    }

    // patch: any of text, body, kind, day, remindAt, done, pinned; an edit that empties both text and body is ignored
    function update(id, patch) {
        const old = items.find(n => n.id === id)
        if (!old || !patch) return false
        const merged = Object.assign({}, old, patch, { id: id, updatedAt: Date.now() })
        if (typeof patch.text === "string") merged.text = patch.text.trim()
        if (patch.remindAt !== undefined && patch.remindAt !== old.remindAt) merged.fired = false
        const clean = N.normalize([merged])[0]
        if (!clean || Object.keys(patch).every(k => k === "updatedAt" || clean[k] === old[k])) return false   // empty or unchanged
        return _commit(items.map(n => n.id === id ? clean : n))
    }

    function toggleDone(id) { const n = items.find(x => x.id === id); return n ? update(id, { done: !n.done }) : false }
    function togglePin(id) { const n = items.find(x => x.id === id); return n ? update(id, { pinned: !n.pinned }) : false }
    function setKind(id, kind) { return update(id, { kind: kind }) }
    function remove(id) { return items.some(n => n.id === id) ? _commit(items.filter(n => n.id !== id)) : false }

    // ── reminders ──
    function _fireDue() {
        if (!_loaded) return
        const due = N.dueReminders(items, Date.now())
        if (!due.length) return
        due.forEach(n => Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Chameleon", qsTr("Reminder"), n.text]))
        items = N.markFired(items, due.map(n => n.id))   // no new item: the cap cannot refuse this
        _dirty = true
        saveTimer.restart()
    }

    function _aim() {
        const t = Date.now()
        const next = N.dueReminders(items, t).length ? { at: t } : N.nextReminder(items, t)
        if (!_loaded || !next) { reminderShot.stop(); return }
        reminderShot.interval = Math.max(200, Math.min(86400000, next.at - t))   // far dates re-check daily
        reminderShot.restart()
    }

    onItemsChanged: _aim()

    Timer { id: reminderShot; repeat: false; onTriggered: { root._fireDue(); root._aim() } }

    // ── persistence ──
    Timer { id: saveTimer; interval: 200; onTriggered: root._save() }

    function _save() {
        if (!_loaded || !_dirty) return
        if (_blocked) { saveError = qsTr("NOTES FILE UNREADABLE · NOT SAVING"); return }
        if (!_dirReady) { if (!mkdirProc.running) mkdirProc.running = true; return }
        _dirty = false
        notesFile.setText(JSON.stringify({ version: 1, notes: items }, null, 2) + "\n")
    }

    function _finishLoad() {
        _loaded = true
        _aim()
        if (_dirty) saveTimer.restart()
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.stateDir]
        onExited: code => {
            if (code === 0) { root._dirReady = true; root._save() }
            else root.saveError = qsTr("NOTES FOLDER COULD NOT BE CREATED")
        }
    }

    FileView {
        id: notesFile
        path: root.stateDir + "/notes.json"
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (root._loaded) return          // our own write echoing back
            root._dirReady = true
            const raw = text()
            let list = null
            try {
                const j = raw.trim() === "" ? {} : JSON.parse(raw)
                if (j && typeof j === "object" && !Array.isArray(j) && (j.notes === undefined || Array.isArray(j.notes))) list = N.normalize(j.notes)
            } catch (e) {}
            if (list === null) {
                root._blocked = true
                root.saveError = qsTr("NOTES FILE UNREADABLE · NOT SAVING")
                root._finishLoad()
                return
            }
            // items added before the file loaded are kept beside it (still dirty, written next); never pruned here
            const ids = {}
            list.forEach(n => ids[n.id] = true)
            root.items = N.sortItems(list.concat(root.items.filter(n => !ids[n.id])))
            root._finishLoad()
            root._fireDue()   // anything that came due while the shell was off
        }
        onLoadFailed: error => {
            // a missing file is an empty store; anything else (permissions, not a file) must not be overwritten
            if (error !== FileViewError.FileNotFound) {
                root._blocked = true
                root.saveError = qsTr("NOTES FILE UNREADABLE · NOT SAVING")
            }
            root._finishLoad()
        }
        onSaved: if (!root._full) root.saveError = ""
        onSaveFailed: {
            root._dirty = true
            root.saveError = qsTr("NOTES NOT SAVED · EDIT TO RETRY")
        }
    }
}
