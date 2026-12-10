.pragma library

// TimeLogic — pure state for the clock's Time popup (services/TimeService.qml): calendar notes pinned to a day with
// optional reminders, several countdown timers, one stopwatch. All times are epoch ms; callers pass `now`.
// Checked by tools/time-check.mjs.

var MAX_NOTES = 200
var MAX_TIMERS = 8
var MAX_LAPS = 20

function pad2(n) { return (n < 10 ? "0" : "") + n }

function dayKey(d) { return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate()) }

function _num(v, fallback) { var n = Number(v); return isFinite(n) ? n : fallback }

function normalizeState(raw) {
    var j = raw && typeof raw === "object" ? raw : {}
    var notes = (Array.isArray(j.notes) ? j.notes : []).filter(function (n) {
        return n && typeof n.id === "string" && typeof n.text === "string" && /^\d{4}-\d{2}-\d{2}$/.test(String(n.day))
    }).slice(0, MAX_NOTES).map(function (n) {
        return { id: n.id, day: String(n.day), text: n.text, remindAt: Math.max(0, _num(n.remindAt, 0)), fired: Boolean(n.fired) }
    })
    var timers = (Array.isArray(j.timers) ? j.timers : []).filter(function (t) {
        return t && typeof t.id === "string" && _num(t.durationMs, 0) > 0
    }).slice(0, MAX_TIMERS).map(function (t) {
        return { id: t.id, label: String(t.label || ""), durationMs: _num(t.durationMs, 0), endsAt: Math.max(0, _num(t.endsAt, 0)),
                 pausedLeft: t.pausedLeft === null || t.pausedLeft === undefined ? null : Math.max(0, _num(t.pausedLeft, 0)) }
    })
    var s = j.stopwatch && typeof j.stopwatch === "object" ? j.stopwatch : {}
    return {
        notes: notes,
        timers: timers,
        stopwatch: { startedAt: Math.max(0, _num(s.startedAt, 0)), baseMs: Math.max(0, _num(s.baseMs, 0)),
                     laps: (Array.isArray(s.laps) ? s.laps : []).map(function (l) { return Math.max(0, _num(l, 0)) }).slice(0, MAX_LAPS) }
    }
}

// ── calendar notes + reminders ──
function notesFor(notes, day) {
    return (notes || []).filter(function (n) { return n.day === day }).sort(function (a, b) {
        return (a.remindAt || Infinity) - (b.remindAt || Infinity)
    })
}

function noteDays(notes) {
    var out = {}
    ;(notes || []).forEach(function (n) { out[n.day] = true })
    return out
}

// "14:30" / "9:05" / "930" -> { h, m } or null
function parseClock(text) {
    var s = String(text || "").trim()
    var m = s.match(/^(\d{1,2})[:.h]?(\d{2})$/)
    if (!m) return null
    var h = Number(m[1]), mm = Number(m[2])
    if (h > 23 || mm > 59) return null
    return { h: h, m: mm }
}

function reminderAt(day, clockText) {
    var c = parseClock(clockText)
    var p = String(day).split("-").map(Number)
    if (!c || p.length !== 3) return 0
    return new Date(p[0], p[1] - 1, p[2], c.h, c.m, 0, 0).getTime()
}

function addNote(notes, id, day, text, remindAt) {
    var clean = String(text || "").trim()
    if (!clean) return notes
    return [{ id: id, day: day, text: clean, remindAt: Math.max(0, Number(remindAt) || 0), fired: false }].concat(notes || []).slice(0, MAX_NOTES)
}

function removeNote(notes, id) { return (notes || []).filter(function (n) { return n.id !== id }) }

// everything changed before time.json finished loading survives the load: notes and timers merged by id, and a
// stopwatch the user already started (or lapped) wins over the saved one
function mergeState(fileState, local) {
    var f = fileState || {}, l = local || {}
    var lsw = l.stopwatch || {}
    var touched = (lsw.startedAt || 0) > 0 || (lsw.baseMs || 0) > 0 || (lsw.laps || []).length > 0
    var haveT = {}
    ;(f.timers || []).forEach(function (t) { haveT[t.id] = true })
    return {
        notes: mergeNotes(f.notes, l.notes),
        timers: (l.timers || []).filter(function (t) { return t && !haveT[t.id] }).concat(f.timers || []).slice(0, MAX_TIMERS),
        // a stopwatch started early wins, but keeps the saved laps if it has none of its own yet
        stopwatch: touched ? { startedAt: lsw.startedAt || 0, baseMs: lsw.baseMs || 0,
                               laps: (lsw.laps || []).length ? lsw.laps : ((f.stopwatch || {}).laps || []) } : f.stopwatch
    }
}

// notes added before time.json finished loading are kept: the file's notes plus any local note the file lacks
function mergeNotes(fileNotes, localNotes) {
    var have = {}
    ;(fileNotes || []).forEach(function (n) { have[n.id] = true })
    var extra = (localNotes || []).filter(function (n) { return n && !have[n.id] })
    return extra.concat(fileNotes || []).slice(0, MAX_NOTES)
}

// the next reminder still to fire -> { id, at } | null
function nextReminder(notes, now) {
    var best = null
    ;(notes || []).forEach(function (n) {
        if (!n.fired && n.remindAt > 0 && (!best || n.remindAt < best.at)) best = { id: n.id, at: n.remindAt }
    })
    return best
}

function dueReminders(notes, now) {
    return (notes || []).filter(function (n) { return !n.fired && n.remindAt > 0 && n.remindAt <= now })
}

function markFired(notes, ids) {
    return (notes || []).map(function (n) { return ids.indexOf(n.id) >= 0 ? Object.assign({}, n, { fired: true }) : n })
}

// ── timers ──
function addTimer(timers, id, durationMs, now, label) {
    var d = Math.round(Number(durationMs) || 0)
    if (d < 1000 || (timers || []).length >= MAX_TIMERS) return timers || []
    return (timers || []).concat([{ id: id, label: String(label || ""), durationMs: d, endsAt: now + d, pausedLeft: null }])
}

function timerLeft(t, now) { return t.pausedLeft !== null ? t.pausedLeft : Math.max(0, t.endsAt - now) }

function toggleTimer(timers, id, now) {
    return (timers || []).map(function (t) {
        if (t.id !== id) return t
        if (t.pausedLeft !== null) return Object.assign({}, t, { endsAt: now + t.pausedLeft, pausedLeft: null })
        return Object.assign({}, t, { pausedLeft: Math.max(0, t.endsAt - now) })
    })
}

function removeTimer(timers, id) { return (timers || []).filter(function (t) { return t.id !== id }) }

function runningTimers(timers) { return (timers || []).filter(function (t) { return t.pausedLeft === null }) }

function dueTimers(timers, now) { return runningTimers(timers).filter(function (t) { return t.endsAt <= now }) }

function nearestTimer(timers, now) {
    var run = runningTimers(timers).filter(function (t) { return t.endsAt > now })
    run.sort(function (a, b) { return a.endsAt - b.endsAt })
    return run.length ? run[0] : null
}

// ── stopwatch ──
function swRunning(sw) { return !!sw && sw.startedAt > 0 }

function swElapsed(sw, now) { return !sw ? 0 : sw.baseMs + (sw.startedAt > 0 ? Math.max(0, now - sw.startedAt) : 0) }

function swToggle(sw, now) {
    if (swRunning(sw)) return { startedAt: 0, baseMs: swElapsed(sw, now), laps: sw.laps.slice() }
    return { startedAt: now, baseMs: sw.baseMs, laps: sw.laps.slice() }
}

function swLap(sw, now) {
    var e = swElapsed(sw, now)
    if (e <= 0) return sw
    return { startedAt: sw.startedAt, baseMs: sw.baseMs, laps: [e].concat(sw.laps).slice(0, MAX_LAPS) }
}

function swReset() { return { startedAt: 0, baseMs: 0, laps: [] } }

// ── formatting ──
// 754000 -> "12:34"; 3_754_000 -> "1:02:34"; tenths adds ".5"
function fmt(ms, tenths) {
    var t = Math.max(0, Math.floor(Number(ms) || 0))
    var h = Math.floor(t / 3600000), m = Math.floor((t % 3600000) / 60000), s = Math.floor((t % 60000) / 1000)
    var out = (h > 0 ? h + ":" + pad2(m) : pad2(m)) + ":" + pad2(s)
    return tenths ? out + "." + Math.floor((t % 1000) / 100) : out
}

// countdowns round up, so "00:00" only shows at zero
function fmtLeft(ms) { return fmt(Math.ceil(Math.max(0, Number(ms) || 0) / 1000) * 1000) }

// what the clock pill shows beside the time: the nearest countdown, else a running stopwatch, else ""
function pillText(state, now) {
    var t = nearestTimer(state.timers, now)
    if (t) return "T " + fmtLeft(t.endsAt - now)
    if (swRunning(state.stopwatch)) return "SW " + fmt(swElapsed(state.stopwatch, now))
    return ""
}

// whether anything needs a per-second tick (zero idle cost otherwise)
function ticking(state) { return runningTimers(state.timers).length > 0 || swRunning(state.stopwatch) }
