.pragma library
.import "NotesLogic.js" as N
.import "NotesRepeat.js" as R

// NotesPhrase — a note written the way people write it: "ring the dentist friday 14:30", "gym every monday 07:00". toGrammar
// turns the day and time at the END of the line into NotesLogic's "@fri 14:30" (a day in the middle stays a word), read() is
// what Enter keeps: a dated line is a to-do. when() and dayName() say a day in plain words. Checked by tools/notes-phrase-check.mjs.

var WD = N.WEEKDAYS
var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
// "report by friday": the day is part of the sentence, so the words stay whole and the date is kept beside them
var HOLDS = /^(for|by|until|till|since|from|before|after|this|last|than)$/i

function weekday(w) {   // "fri", "friday" -> 0..6, -1
    if (w.length < 3) return -1
    for (var i = 0; i < 7; i++) if (WD[i] === w || WD[i].slice(0, 3) === w) return i
    return -1
}
function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1) }

// -> { text, whole }: the line in the @ grammar, and the words to keep when the day belongs to the sentence ("" = the usual); free: only a time was written
function toGrammar(line, now) {
    var s = String(line || "").trim(), none = { text: s, whole: "" }
    var had = s.match(/(^|\s)@([A-Za-z0-9-]+)(?=\s|$)/g) || []
    if (had.some(function (t) { var w = t.trim().slice(1); return R.repeatToken(w) !== "" || N.resolveDay(w, now) !== "" })) return none   // written the old way
    var w = s.split(/\s+/), i = w.length, cut = i, day = "", clock = "", whole = false
    while (i > 1) {
        var t = w[i - 1].toLowerCase().replace(/[.,!]$/, ""), before = w[i - 2].toLowerCase(), m = t.match(/^([01]?\d|2[0-3])([:h.])([0-5]\d)$/), wd = weekday(t)
        if (!clock && m && (m[2] !== "." || before === "at" || weekday(before) >= 0 || /^(today|tomorrow)$/.test(before)))   // "pay 14.30" is a price
            clock = m[1] + ":" + m[3]
        else if (!day && (t === "today" || t === "tomorrow")) day = t
        else if (!day && t === "tonight") { day = "today"; if (!clock) clock = "20:00" }
        else if (!day && t === "daily") day = "daily"
        else if (!day && before === "every" && i > 2 && (t === "day" || t === "weekday" || wd >= 0)) { day = t === "day" ? "daily" : t === "weekday" ? "weekdays" : "every-" + WD[wd].slice(0, 3); i-- }
        else if (!day && wd >= 0 && (t.length > 3 || clock || before === "on" || before === "next")) day = WD[wd]   // "sat" alone may be a verb
        else break
        i--
        cut = i
        if (i > 1 && day && HOLDS.test(w[i - 1])) { whole = true; break }
        if (i > 1 && /^(at|on|next)$/i.test(w[i - 1])) { i--; cut = i }
    }
    if (!day && !clock) return none
    var free = !day
    if (free) {
        var p = clock.split(":").map(Number), d = new Date(now)
        day = p[0] * 60 + p[1] > d.getHours() * 60 + d.getMinutes() ? "today" : "tomorrow"
    }
    return { text: w.slice(0, cut).join(" ") + " @" + day + (clock ? " " + clock : ""), whole: whole ? s.replace(/^\[\s?\]\s?/, "") : "", free: free }
}

// written under a day of the Days list: that day, unless the line names one itself
function onDay(line, day, now) {
    var s = String(line || "").trim(), g = toGrammar(s, now)
    if (s === "" || day === "") return s
    if (g.free) return g.text.replace(/ @(today|tomorrow) (\S+)$/, " @" + day + " $2")
    return g.text !== s || N.parseCapture(s, "note", now).day ? s : s + " @" + day
}

// what Enter keeps -> NotesLogic.parseCapture's answer
function read(line, todo, now) {
    var g = toGrammar(line, now), p = N.parseCapture(g.text, todo ? "todo" : "note", now)
    if (!p.ok) return p
    if (g.whole) p.text = g.whole
    if (p.day) p.kind = "todo"
    return p
}

// ── days in words ──
function dateOf(key) { var p = key.split("-").map(Number); return new Date(p[0], p[1] - 1, p[2]) }
function daysFrom(key, now) { var d = new Date(now); return Math.round((dateOf(key).getTime() - new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()) / 864e5) }
function shift(key, n) { var d = dateOf(key); return N.dayKeyOf(new Date(d.getFullYear(), d.getMonth(), d.getDate() + n)) }
// "Today", "Tomorrow", "Friday" (this week), "2 January"; full: "Friday 25 December"
function dayName(key, now, full) {
    if (!key) return ""
    var n = daysFrom(key, now), d = dateOf(key), date = d.getDate() + " " + MONTHS[d.getMonth()]
    if (n === 0) return "Today"
    if (n === 1) return "Tomorrow"
    if (n === -1) return "Yesterday"
    return full ? cap(WD[d.getDay()]) + " " + date : n > 1 && n < 7 ? cap(WD[d.getDay()]) : date
}
function repeatName(r) {
    return !r ? "" : r === "daily" ? "Every day" : r === "weekdays" ? "Every weekday" : r === "weekly" ? "Every week" : r === "monthly" ? "Every month"
        : "Every " + cap(WD.filter(function (d) { return d.slice(0, 3) === r })[0] || "")
}
function clockOf(ms) { if (!(ms > 0)) return ""; var d = new Date(ms); return N.pad(d.getHours()) + ":" + N.pad(d.getMinutes()) }
// "Friday 25 December at 14:30, every Friday"
function when(day, clock, repeat, now) {
    var d = dayName(day, now, true)
    return !day ? "" : (/^(To|Ye)/.test(d) ? d.toLowerCase() : d) + (clock ? " at " + clock : "") + (repeat ? ", e" + repeatName(repeat).slice(1) : "")
}
// the store's short faults ("[!] NOTES FULL") as a sentence: "[!] Notes full"
function plain(message) {
    var m = String(message || "").replace(/^\[!\]\s*/, "").replace(/\s+·\s+/g, ", ")
    if (m === "") return ""
    return (message.indexOf("[!]") === 0 ? "[!] " : "") + (m === m.toUpperCase() ? cap(m.toLowerCase()) : m)
}
