import QtQuick
import qs.services
import "../../services/notes/NotesBoard.js" as B
import "../../services/notes/NotesPhrase.js" as P
import "../../services/notes/NotesWeb.js" as W

// NotesBook — what the page of notes shows and what can be done to it, without any drawing: the open tab, the search, the rows
// (NotesBoard), what is joined to what (NotesWeb, `web`), and every change with its way back. Undo is offered for undoMs.
QtObject {
    id: book
    property string tab: "all"                   // all | todo | vault | days | scratch
    property string place: ""                    // the open place of the Vault: new lines go there, the graph shows it
    property bool linking: false                 // something shows what is joined: `web` is kept up to date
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
        vault: NotesVault.vault, place: place, home: qsTr("Home"), misc: qsTr("Misc"),
        dated: tab === "days" && !finding ? B.timed(TimeService.notesFor(day), day) : [] })
    readonly property var keys: rows.map(r => r.key)
    readonly property var byKey: { const m = {}; rows.forEach(r => m[r.key] = r); return m }
    readonly property var web: linking ? W.web(NotesService.items, NotesVault.vault) : ({ nodes: [], edges: [], guesses: [], near: {} })
    readonly property var week7: [0, 1, 2, 3, 4, 5, 6].map(i => P.shift(today, week + i))
    readonly property string trouble: fault !== "" ? fault : NotesService.saveError !== "" ? P.plain("[!] " + NotesService.saveError) : NotesService.padError !== "" ? P.plain("[!] " + NotesService.padError) : NotesVault.saveError !== "" ? P.plain("[!] " + NotesVault.saveError) : ""

    function begin() {
        now = Date.now()
        today = TimeService.dayKey(new Date())
        tab = "all"; place = ""; finding = false; query = ""; day = today; week = 0; menuKey = ""; undoStep = null; fault = ""
    }
    function item(id) { return NotesService.items.find(n => n.id === id) ?? null }
    function setTab(t) { tab = t; menuKey = ""; fault = "" }
    function turnTab(d) { const i = B.TABS.indexOf(tab); setTab(B.TABS[(i + d + B.TABS.length) % B.TABS.length]) }
    function setFinding(on) { finding = on; query = ""; menuKey = "" }
    function near(key, d) { return B.step(rows, key, d) }

    // ── writing ──
    function line(text) { return tab === "days" ? P.onDay(text, day, now) : text }
    // the place a line goes to: the one its # names, or the open one
    function goes(text) { return W.tag(NotesVault.vault, text).place || (tab === "vault" && !finding ? place : "") }
    function bare(text) { const t = W.tag(NotesVault.vault, text).text; return t === "" ? text : t }
    function read(text) { return P.read(line(bare(text)), tab === "todo", now) }
    function hint(text) {
        if (text.trim() === "") return ""
        const p = read(text), to = goes(text)
        return p.error ? P.plain(p.hint) : (p.kind === "todo" ? qsTr("To-do") : qsTr("Note")) + (p.day ? ", " + P.when(p.day, p.clock, p.repeat, now) : "") + (to ? qsTr(", in %1").arg(NotesVault.nameOf(to)) : "")
    }
    // -> the new item's id, or "" (fault says why; the caller keeps the words)
    function write(text) {
        now = Date.now()
        const to = goes(text), r = NotesService.capture(line(bare(text)), tab === "todo" ? "jot-todo" : "jot", win)
        fault = r.ok ? "" : P.plain(r.message)
        if (!r.ok) return ""
        const n = item(r.id)
        if (to && to !== W.MISC && r.id) { undoStep = null; if (!NotesVault.move(r.id, to)) refused() }
        if (n && tab === "days" && week7.indexOf(n.day) >= 0) day = n.day
        else if (tab === "scratch" || tab === "days") setTab("all")
        else if (tab === "vault") place = to || W.MISC
        return r.id
    }

    // ── changing: each -> true when it was done ──
    readonly property Timer undoTimer: Timer { interval: book.undoMs; onTriggered: book.undoStep = null }
    function offer(say, back) { undoStep = { say: say, back: back }; undoTimer.restart() }
    function refused() { fault = P.plain("[!] " + (NotesService.saveError || NotesVault.saveError || qsTr("Not saved"))); return false }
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

    // ── the vault: places and what is joined ──
    function title(id) { const n = item(id); return n ? n.text || B.firstLine(n.body) : "" }
    function _vault(was, ok, say) {              // a change of the vault alone, with its way back
        fault = ""
        if (!ok) return refused()
        offer(say, () => NotesVault.commit(was))
        return true
    }
    function toPlace(id, to) { const was = NotesVault.vault; return W.placeOf(was, id) !== to && _vault(was, NotesVault.move(id, to), qsTr("Moved to %1").arg(NotesVault.nameOf(to))) }
    function join(a, b) { const was = NotesVault.vault; return a !== b && !!item(a) && !!item(b) && _vault(was, NotesVault.join(a, b), qsTr("Joined to %1").arg(title(b))) }
    function cut(a, b) {                         // the tie, and the [[ ]] in either text
        const was = NotesVault.vault, x = item(a), y = item(b)
        if (!x || !y) return false
        fault = ""
        const old = [[x, y], [y, x]].map(p => ({ id: p[0].id, was: p[0].body, now: W.unlink(p[0].body, p[1].text) })).filter(c => c.was !== c.now)
        if (!old.every(c => NotesService.update(c.id, { body: c.now })) || !NotesVault.cut(a, b)) return refused()
        offer(qsTr("Cut from %1").arg(title(b)), () => NotesVault.commit(was) && old.every(c => NotesService.update(c.id, { body: c.was })))
        return true
    }
    function addPlace(name) {                    // -> its id, "" when refused
        const was = NotesVault.vault, id = NotesVault.addPlace(name)
        if (id === "") { refused(); return "" }
        if (was !== NotesVault.vault) _vault(was, true, qsTr("New project: %1").arg(NotesVault.nameOf(id)))
        return id
    }
    function renamePlace(id, name) { const was = NotesVault.vault; return _vault(was, NotesVault.renamePlace(id, name), qsTr("Now called %1").arg(NotesVault.nameOf(id))) }
    function dropPlace(id) {
        const was = NotesVault.vault, name = NotesVault.nameOf(id)
        if (!_vault(was, NotesVault.dropPlace(id), qsTr("Deleted: %1. Its notes are in Misc").arg(name))) return false
        if (place === id) place = ""
        return true
    }
    function openPlace(id) { finding = false; menuKey = ""; if (tab !== "vault") { tab = "vault"; place = id } else place = place === id ? "" : id }
    function addBeside(id) {                     // a new note joined to `id`, in its place -> its id
        const to = NotesVault.placeOf(id), n = NotesService.add("note", qsTr("New note"), "", 0, null)
        fault = ""
        if (n === "") { refused(); return "" }
        NotesVault.move(n, to); NotesVault.join(id, n)
        offer(qsTr("New note, joined to %1").arg(title(id)), () => NotesService.remove(n))
        return n
    }
    // a note got another title: the [[ ]] that name it follow, unless another note still has the old one
    function renamed(was, now) {
        if (was === now || !W.safeTitle(was) || !W.safeTitle(now) || W.titles(NotesService.items)[was.trim().toLowerCase()]) return
        NotesService.items.forEach(n => { const b = n.body.indexOf("[[") < 0 ? n.body : W.relink(n.body, was, now); if (b !== n.body) NotesService.update(n.id, { body: b }) })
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
