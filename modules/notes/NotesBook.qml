import QtQuick
import qs.services
import "../../services/notes/NotesBoard.js" as B
import "../../services/notes/NotesPhrase.js" as P

// NotesBook — what the page of notes shows and what can be done to it, without any drawing: the open tab, the search, the rows
// (NotesBoard), and every change with its way back. Undo is offered for undoMs.
QtObject {
    id: book
    property string tab: "all"                   // all | todo | note | days | scratch
    property bool finding: false
    property string query: ""
    property string today: TimeService.dayKey(new Date())
    property string day: today                   // the day the Days tab shows
    property int week: 0                         // the first day of its row, counted from today
    property var win: null                       // the window beside the page, as a tag
    property double now: Date.now()
    property string menuKey: ""                  // the row whose three dots are open
    property var undoStep: null                  // { say, back }
    property string fault: ""                    // a change the store refused
    property int undoMs: 7000
    readonly property var rows: tab === "scratch" && !finding ? [] : B.rows(NotesService.items, { tab: tab, query: finding ? query : "", day: day, now: now, win: win,
        dated: tab === "days" && !finding ? B.timed(TimeService.notesFor(day), day) : [] })
    readonly property var keys: rows.map(r => r.key)
    readonly property var byKey: { const m = {}; rows.forEach(r => m[r.key] = r); return m }
    readonly property var week7: [0, 1, 2, 3, 4, 5, 6].map(i => P.shift(today, week + i))
    readonly property string trouble: fault !== "" ? fault : NotesService.saveError !== "" ? P.plain("[!] " + NotesService.saveError) : NotesService.padError !== "" ? P.plain("[!] " + NotesService.padError) : ""

    function begin() {
        now = Date.now()
        today = TimeService.dayKey(new Date())
        tab = "all"; finding = false; query = ""; day = today; week = 0; menuKey = ""; undoStep = null; fault = ""
    }
    function item(id) { return NotesService.items.find(n => n.id === id) ?? null }
    function setTab(t) { tab = t; menuKey = ""; fault = "" }
    function turnTab(d) { const i = B.TABS.indexOf(tab); setTab(B.TABS[(i + d + B.TABS.length) % B.TABS.length]) }
    function setFinding(on) { finding = on; query = ""; menuKey = "" }
    function near(key, d) { return B.step(rows, key, d) }

    // ── writing ──
    function line(text) { return tab === "days" ? P.onDay(text, day, now) : text }
    function read(text) { return P.read(line(text), tab === "todo", now) }
    function hint(text) {
        if (text.trim() === "") return ""
        const p = read(text)
        return p.error ? P.plain(p.hint) : (p.kind === "todo" ? qsTr("To-do") : qsTr("Note")) + (p.day ? ", " + P.when(p.day, p.clock, p.repeat, now) : "")
    }
    // -> the new item's id, or "" (fault says why; the caller keeps the words)
    function write(text) {
        now = Date.now()
        const r = NotesService.capture(line(text), tab === "todo" ? "jot-todo" : "jot", win)
        fault = r.ok ? "" : P.plain(r.message)
        if (!r.ok) return ""
        const n = item(r.id)
        if (n && tab === "days" && week7.indexOf(n.day) >= 0) day = n.day
        else if (tab === "scratch" || tab === "days" || (tab === "note" && n && n.kind !== "note")) setTab("all")
        return r.id
    }

    // ── changing: each -> true when it was done ──
    readonly property Timer undoTimer: Timer { interval: book.undoMs; onTriggered: book.undoStep = null }
    function offer(say, back) { undoStep = { say: say, back: back }; undoTimer.restart() }
    function refused() { fault = P.plain("[!] " + (NotesService.saveError || qsTr("Not saved"))); return false }
    function tick(id) {
        const n = item(id)
        if (!n || n.kind !== "todo") return false
        fault = ""
        if (!NotesService.toggleDone(id)) return NotesService.saveError ? refused() : false        // a second tick of a repeating one is ignored
        const m = item(id)
        if (n.done) undoStep = null
        else if (m && !m.done) offer(qsTr("Done. Next: %1").arg(P.dayName(m.day, now, true)), () => NotesService.undoAdvance(id))
        else offer(qsTr("Done: %1").arg(n.text), () => NotesService.toggleDone(id))
        return true
    }
    function pin(id) { menuKey = ""; return NotesService.togglePin(id) || refused() }
    function swapKind(id) {
        const n = item(id)
        if (!n) return false
        const was = n.kind, to = was === "todo" ? "note" : "todo"
        menuKey = ""
        if (!NotesService.setKind(id, to)) return refused()
        offer(to === "todo" ? qsTr("Now a to-do") : qsTr("Now a note"), () => NotesService.setKind(id, was))
        return true
    }
    function drop(key) {
        const row = byKey[key], n = row ? row.n : item(key)
        if (!n) return false
        const copy = ShellState.clone(n)
        menuKey = ""
        fault = ""
        if (copy.time) {
            if (!TimeService.removeNote(copy.tid)) return false
            offer(qsTr("Deleted: %1").arg(copy.text), () => TimeService.addNote(copy.day, copy.text, P.clockOf(copy.remindAt)) || TimeService.addNote(copy.day, copy.text, ""))
            return true
        }
        if (!NotesService.remove(copy.id)) return refused()
        offer(qsTr("Deleted: %1").arg(copy.text), () => NotesService.restore(copy))
        return true
    }
    function undo() {
        const u = undoStep
        if (!u) return false
        if (!u.back()) { refused(); undoTimer.restart(); return false }        // the offer stays
        undoTimer.stop()
        undoStep = null
        fault = ""
        return true
    }
}
