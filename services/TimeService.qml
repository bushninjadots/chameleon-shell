pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "time/TimeLogic.js" as T

// TimeService — the clock's Time popup: calendar notes pinned to a day (optional reminder), several countdown timers
// and one stopwatch, kept in ~/.local/state/chameleon/time.json (shell-written). Zero idle cost: `now` ticks once a
// second only while a timer or the stopwatch runs; reminders use one one-shot Timer aimed at the next due time.
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("HOME") || "") + "/.local/state/chameleon"
    property var notes: []
    property var timers: []
    property var stopwatch: T.swReset()
    property real now: Date.now()
    readonly property var snapshot: ({ notes: root.notes, timers: root.timers, stopwatch: root.stopwatch })
    readonly property bool ticking: T.ticking(snapshot)
    readonly property string pillText: T.pillText(snapshot, now)
    readonly property var noteDays: T.noteDays(notes)
    readonly property var nextReminder: T.nextReminder(notes, now)
    property bool _loaded: false
    property bool _dirReady: false
    property bool _pending: false            // changed before time.json loaded: merged and saved once it has

    function _id(p) { return p + Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36) }
    function _commit() { now = Date.now(); if (_loaded) saveTimer.restart(); else _pending = true }

    // ── calendar notes ──
    function notesFor(day) { return T.notesFor(notes, day) }
    function addNote(day, text, clockText) {
        const at = clockText ? T.reminderAt(day, clockText) : 0
        if (clockText && !at) return false
        const next = T.addNote(notes, _id("n"), day, text, at)
        if (next === notes) return false
        notes = next
        _commit()
        return true
    }
    function removeNote(id) {
        const next = T.removeNote(notes, id)
        if (next.length === notes.length) return false
        notes = next
        _commit()
        return true
    }

    // ── timers ──
    function addTimer(minutes, label) { timers = T.addTimer(timers, _id("t"), Math.round(Number(minutes) * 60000), Date.now(), label); _commit() }
    function toggleTimer(id) { timers = T.toggleTimer(timers, id, Date.now()); _commit() }
    function removeTimer(id) { timers = T.removeTimer(timers, id); _commit() }
    function timerLeft(t) { return T.timerLeft(t, now) }

    // ── stopwatch ──
    function swToggle() { stopwatch = T.swToggle(stopwatch, Date.now()); _commit() }
    function swLap() { stopwatch = T.swLap(stopwatch, Date.now()); _commit() }
    function swReset() { stopwatch = T.swReset(); _commit() }
    readonly property bool swRunning: T.swRunning(stopwatch)
    readonly property real swElapsed: T.swElapsed(stopwatch, now)

    function fmt(ms, tenths) { return T.fmt(ms, tenths) }
    function fmtLeft(ms) { return T.fmtLeft(ms) }
    function dayKey(d) { return T.dayKey(d) }

    function _notify(title, body) {
        Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Chameleon", "--", title, body])
    }

    function _fireDue() {
        const t = Date.now()
        now = t
        const doneTimers = T.dueTimers(timers, t)
        if (doneTimers.length) {
            doneTimers.forEach(x => _notify(qsTr("Timer done"), (x.label || T.fmt(x.durationMs)) + " " + qsTr("is up")))
            timers = timers.filter(x => doneTimers.indexOf(x) < 0)
        }
        const dueNotes = T.dueReminders(notes, t)
        if (dueNotes.length) {
            dueNotes.forEach(n => _notify(qsTr("Reminder"), n.text))
            notes = T.markFired(notes, dueNotes.map(n => n.id))
        }
        if (doneTimers.length || dueNotes.length) saveTimer.restart()
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.ticking
        onTriggered: root._fireDue()
    }

    // one shot to the next reminder, re-aimed whenever it changes. A timer stands still while the computer sleeps, so it
    // looks at the clock at least once a minute: a reminder that came due during sleep fires right after waking.
    onNextReminderChanged: _aim()
    on_LoadedChanged: _aim()
    function _aim() {
        if (!_loaded || !nextReminder) { reminderShot.stop(); return }
        reminderShot.interval = Math.max(200, Math.min(60000, nextReminder.at - Date.now()))
        reminderShot.restart()
    }
    Timer {
        id: reminderShot
        repeat: false
        onTriggered: { root._fireDue(); root._aim() }
    }

    Timer { id: saveTimer; interval: 200; onTriggered: root._save() }

    function _save() {
        if (!_dirReady) { if (!mkdirProc.running) mkdirProc.running = true; return }
        stateFile.setText(JSON.stringify({ version: 1, notes: notes, timers: timers, stopwatch: stopwatch }, null, 2) + "\n")
    }

    Process {
        id: mkdirProc
        command: ["mkdir", "-p", root.stateDir]
        onExited: code => { if (code === 0) { root._dirReady = true; root._save() } }
    }

    FileView {
        id: stateFile
        path: root.stateDir + "/time.json"
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (root._loaded) return
            let j = null
            try { j = JSON.parse(text()) } catch (e) {}
            // anything changed before the file loaded (a note, a timer, the stopwatch) is kept, not overwritten
            const s = root._pending ? T.mergeState(T.normalizeState(j), root.snapshot) : T.normalizeState(j)
            root.notes = s.notes
            root.timers = s.timers
            root.stopwatch = s.stopwatch
            root._dirReady = true
            root._loaded = true
            root._fireDue()   // anything that came due while the shell was off
            if (root._pending) { root._pending = false; saveTimer.restart() }
        }
        onLoadFailed: { root._loaded = true; if (root._pending) { root._pending = false; saveTimer.restart() } }
    }
}
