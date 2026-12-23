.pragma library
.import "NotesLogic.js" as N
.import "NotesPhrase.js" as P

// NotesBoard — what the page of notes lists, as flat rows: { key, head } for a group's name, { key, n, right, sub, open } for an
// item (right: its time, sub: a second line, open: it can be opened). Late and due first, then what has no day, then the notes
// made with the window beside the page. Pure; checked by tools/notes-phrase-check.mjs.

var TABS = ["all", "todo", "note", "days", "scratch"]

function firstLine(s) { return N.oneLine((String(s || "").split("\n").filter(function (l) { return l.trim() !== "" })[0]) || "") }
function soon(a, b) { return a.day < b.day ? -1 : a.day > b.day ? 1 : (a.remindAt || Infinity) - (b.remindAt || Infinity) || b.createdAt - a.createdAt || 0 }
function rowOf(n, o) {
    var off = n.day ? P.daysFrom(n.day, o.now) : 0, clock = P.clockOf(n.remindAt)
    var name = n.day && o.tab !== "days" && (off > 1 || off < 0 || o.query) ? P.dayName(n.day, o.now) : ""
    return { key: n.id, n: n, right: [name, clock].filter(function (x) { return x !== "" }).join(" "),
             sub: n.repeat ? P.repeatName(n.repeat) : n.body ? firstLine(n.body) : "", open: !n.time }
}
// o: { tab, query, day, now, win (a window tag), dated (that day's lines of the time store) }
function rows(items, o) {
    var all = items || [], out = [], q = N.oneLine(o.query).toLowerCase()
    function group(name, list) {
        if (!list.length) return
        out.push({ key: "h:" + name, head: name })
        list.forEach(function (n) { out.push(rowOf(n, o)) })
    }
    if (q) {
        var hits = all.filter(function (n) { return (n.text + " " + n.body).toLowerCase().indexOf(q) >= 0 })
        group(hits.length === 1 ? "1 found" : hits.length + " found", hits)
        return out
    }
    if (o.tab === "days") {
        group(P.dayName(o.day, o.now, true), all.filter(function (n) { return n.day === o.day }).concat(o.dated || []).sort(soon))
        return out
    }
    var live = all.filter(function (n) { return !n.done }), due = live.filter(function (n) { return n.day !== "" }).sort(soon)
    function at(f) { return due.filter(function (n) { return f(P.daysFrom(n.day, o.now)) && (o.tab !== "note" || n.kind === "note") && (o.tab !== "todo" || n.kind === "todo") }) }
    if (o.tab !== "note") {
        group("Late", at(function (d) { return d < 0 }))
        group("Today", at(function (d) { return d === 0 }))
        group("Tomorrow", at(function (d) { return d === 1 }))
        group("Later", at(function (d) { return d > 1 }))
        group("Any time", live.filter(function (n) { return n.kind === "todo" && n.day === "" }))
    }
    if (o.tab === "todo") group("Done", all.filter(function (n) { return n.kind === "todo" && n.done }).sort(function (a, b) { return b.doneAt - a.doneAt }).slice(0, 40))
    if (o.tab !== "todo") {
        var notes = all.filter(function (n) { return n.kind === "note" && (n.day === "" || o.tab === "note") }), w = N.cleanTag(o.win)
        function mine(n) { return !!w && !!n.src && (n.src.addr === w.addr || n.src.app === w.app) }
        group("With " + (w ? P.cap(N.cut(w.app.split(".").pop() || w.title, 24)) : ""), N.windowFirst(notes.filter(mine), w))
        group("Notes", notes.filter(function (n) { return !mine(n) }))
        group("Loose lines", live.filter(function (n) { return n.kind === "scratch" && n.day === "" }))
    }
    return out
}
// the item row next to `key`, going d (+1 / -1) past the group names; "" when there is none. No key: the first or last
function step(list, key, d) {
    var i = -1
    for (var k = 0; k < list.length; k++) if (list[k].key === key) i = k
    if (i < 0) i = d > 0 ? -1 : list.length
    for (i += d; i >= 0 && i < list.length; i += d) if (list[i].n) return list[i].key
    return ""
}
// the time store's lines of one day (TimeService.notesFor) as rows: they can only be read and deleted
function timed(notes, day) {
    return (notes || []).map(function (t) { return { id: "t:" + t.id, tid: t.id, time: true, kind: "note", text: t.text, body: "", day: day, remindAt: t.remindAt || 0, repeat: "", done: false, pinned: false, createdAt: 0 } })
}
