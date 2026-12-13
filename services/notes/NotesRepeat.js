.pragma library

// NotesRepeat — pure helpers for repeating to-dos (NotesLogic, NotesService, the to-do lists): the repeat words (@daily,
// @weekdays, @weekly, @monthly, @every-mon .. @every-sun), the anchors stored on an item, the next occurrence, and the
// guards that keep a stale reminder toast or a second press from skipping an occurrence (plus the undo of an advance).
// No Date.now(): callers pass `now` (ms). Checked by tools/notes-check.mjs.

// an item's `repeat`: the first four are @words, the weekdays come as @every-mon .. @every-sun
var REPEATS = ["daily", "weekdays", "weekly", "monthly", "mon", "tue", "wed", "thu", "fri", "sat", "sun"]
var WD3 = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
var DAY_RE = /^\d{4}-\d{2}-\d{2}$/
var CLOCK_RE = /^([01]\d|2[0-3]):[0-5]\d$/
var ADVANCE_MS = 5000   // after an advance: a second tick is ignored, and the side panel offers its undo

function pad(n) { return (n < 10 ? "0" : "") + n }
function dayKeyOf(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
function num(v) { var n = Number(v); return isFinite(n) ? n : 0 }
function str(v) { return typeof v === "string" ? v : "" }
function dayStart(now) { var d = new Date(now); return new Date(d.getFullYear(), d.getMonth(), d.getDate()) }
function atClock(d, c) { return new Date(d.getFullYear(), d.getMonth(), d.getDate(), c.h, c.m, 0, 0).getTime() }
function isRepeat(item) { return !!item && REPEATS.indexOf(item.repeat) >= 0 }

// normalize()'s part: a to-do's repeat and its anchors, kept across advances and snoozes. repeatClock "HH:MM" is the time
// the user typed (a snooze moves only this occurrence's remindAt; a DST gap never shifts it); monthly's repeatDom 1..31
// is the day of month asked for (Jan 31 -> Feb 28 -> Mar 31). Missing (older items): taken from remindAt / day.
// Anything else (no valid repeat, not a to-do) gets no key at all.
function cleanRepeat(item, n) {
    if (REPEATS.indexOf(n.repeat) < 0 || item.kind !== "todo") return
    item.repeat = n.repeat
    if (CLOCK_RE.test(str(n.repeatClock))) item.repeatClock = n.repeatClock
    else if (item.remindAt > 0) { var t = new Date(item.remindAt); item.repeatClock = pad(t.getHours()) + ":" + pad(t.getMinutes()) }
    if (n.repeat !== "monthly") return
    var dom = num(n.repeatDom)
    if (dom >= 1 && dom <= 31 && dom === Math.floor(dom)) item.repeatDom = dom
    else if (item.day !== "") item.repeatDom = Number(item.day.slice(8))
}

// "daily" | "every-tue" (any case) -> a REPEATS value; "" for anything else ("fri" alone is a one-off date)
function repeatToken(token) {
    var t = String(token || "").toLowerCase()
    if (t.indexOf("every-") === 0) return REPEATS.indexOf(t.slice(6)) >= 4 ? t.slice(6) : ""
    var i = REPEATS.indexOf(t)
    return i >= 0 && i < 4 ? t : ""
}

// the rows' marker: "\u{21bb} DAILY", "\u{21bb} TUE"; "" when not repeating
function repeatLabel(r) { return REPEATS.indexOf(r) >= 0 ? "\u{21bb} " + r.toUpperCase() : "" }

// does day d (a Date) match? anchor { wd, dom }: weekly's weekday, monthly's day (clamped to the month's last day)
function repeatHits(r, d, anchor) {
    var wd = d.getDay()
    if (r === "daily") return true
    if (r === "weekdays") return wd >= 1 && wd <= 5
    if (r === "weekly") return wd === anchor.wd
    if (r === "monthly") return d.getDate() === Math.min(anchor.dom, new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate())
    return WD3[wd] === r
}

// the first day from `from` (a Date at midnight) that matches and, with a clock c {h, m}, whose time is still ahead
function seekRepeat(r, anchor, from, c, now) {
    for (var i = 0; i < 64; i++) {
        var d = new Date(from.getFullYear(), from.getMonth(), from.getDate() + i)
        if (repeatHits(r, d, anchor) && (!c || atClock(d, c) > now)) return d
    }
    return null
}

// a capture's first occurrence: the first match from today (a clock already passed today: the next match). Weekly and
// monthly are anchored on today. -> { day, fields } (fields: what add() stores beside it: repeat and its anchors)
function firstOccurrence(r, c, now) {
    var today = dayStart(now)
    var d = seekRepeat(r, { wd: today.getDay(), dom: today.getDate() }, today, c, now)
    var fields = { repeat: r }
    if (c) fields.repeatClock = pad(c.h) + ":" + pad(c.m)
    if (r === "monthly") fields.repeatDom = today.getDate()
    return { day: d ? dayKeyOf(d) : "", fields: fields }
}

// the next occurrence: strictly after the current day and not in the past (missed ones are skipped, never stacked)
// -> { day, remindAt (0 = no reminder) } | null (not repeating)
function nextOccurrence(item, now) {
    if (!isRepeat(item)) return null
    var p = DAY_RE.test(str(item.day)) ? item.day.split("-").map(Number) : null
    var base = p ? new Date(p[0], p[1] - 1, p[2]) : dayStart(now)
    var after = new Date(base.getFullYear(), base.getMonth(), base.getDate() + 1), today = dayStart(now)
    var c = null
    if (num(item.remindAt) > 0) {
        var k = CLOCK_RE.test(str(item.repeatClock)) ? item.repeatClock.split(":").map(Number) : null, t = new Date(item.remindAt)
        c = k ? { h: k[0], m: k[1] } : { h: t.getHours(), m: t.getMinutes() }
    }
    var anchor = { wd: base.getDay(), dom: num(item.repeatDom) >= 1 ? num(item.repeatDom) : base.getDate() }
    var d = seekRepeat(item.repeat, anchor, after > today ? after : today, c, now)
    return d ? { day: dayKeyOf(d), remindAt: c ? atClock(d, c) : 0 } : null
}

// Done on a repeating to-do: the update() patch that moves it on (still open, re-armed) | null (not repeating)
function advancePatch(item, now) {
    var next = nextOccurrence(item, now)
    return next ? { done: false, day: next.day, remindAt: next.remindAt, fired: false } : null
}

// ── guards and undo ──

// a reminder toast answered after its repeating to-do moved on (ticked meanwhile, another toast's answer): occAt is the
// remindAt the toast fired for. Stale: Done and Snooze do nothing (they would skip, or re-arm a passed occurrence).
function staleAnswer(item, occAt) { return isRepeat(item) && num(occAt) > 0 && num(item.remindAt) !== num(occAt) }

// log: { id: { at, prev: { day, remindAt, fired }, to: { day, remindAt } } } — the last advance of each to-do
function logAdvance(log, item, patch, now) {
    var out = {}
    Object.keys(log || {}).forEach(function (id) { if (now - log[id].at < 60000 && id !== item.id) out[id] = log[id] })
    out[item.id] = { at: now, prev: { day: item.day, remindAt: item.remindAt, fired: item.fired === true }, to: { day: patch.day, remindAt: patch.remindAt } }
    return out
}

function onAdvance(e, item) { return !!e && item.day === e.to.day && num(item.remindAt) === num(e.to.remindAt) }

// moved on less than ADVANCE_MS ago and not touched since: a second tick now is ignored (never skips an occurrence)
function recentAdvance(log, item, now) { var e = item && (log || {})[item.id]; return onAdvance(e, item) && now - e.at < ADVANCE_MS }

// the undo of the last advance: the patch back to the occurrence it left | null (none, or the item changed since)
function undoPatch(log, item) { var e = item && (log || {})[item.id]; return onAdvance(e, item) ? e.prev : null }

function dropAdvance(log, id) { var out = Object.assign({}, log || {}); delete out[id]; return out }
