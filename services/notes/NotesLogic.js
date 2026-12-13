.pragma library
.import "../time/TimeLogic.js" as TL

// NotesLogic — pure helpers for the notes store (services/NotesService.qml): item kinds, the 500 cap, sorting and
// filtering, the capture grammar ("[] call @fri 14:30"), date words and reminders. No Date.now(): callers pass `now` (ms).
// Checked by tools/notes-check.mjs.

var KINDS = ["scratch", "todo", "note"]
var WEEKDAYS = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
var MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
var DAY_RE = /^\d{4}-\d{2}-\d{2}$/
var CLOCK_RE = /^([01]\d|2[0-3]):[0-5]\d$/
// a repeating to-do's `repeat`: the first four are @words, the weekdays come as @every-mon .. @every-sun
var REPEATS = ["daily", "weekdays", "weekly", "monthly", "mon", "tue", "wed", "thu", "fri", "sat", "sun"]

function pad(n) { return (n < 10 ? "0" : "") + n }
function dayKeyOf(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
function num(v) { var n = Number(v); return isFinite(n) ? n : 0 }
function str(v) { return typeof v === "string" ? v : "" }

// text cut to n code points (an emoji is never split); whitespace runs (newlines, tabs) collapse to one space
function cut(s, n) { var a = Array.from(s); return a.length > n ? a.slice(0, n).join("") : s }
function oneLine(v) { return str(v).replace(/\s+/g, " ").trim() }

// a window tag { app (≤64), title (≤200), addr } or null: the address is what the tag focuses, so one without it is no tag
function cleanTag(s) {
    if (!s || typeof s !== "object" || typeof s.addr !== "string" || s.addr === "") return null
    var app = cut(oneLine(s.app), 64), title = cut(oneLine(s.title), 200)
    return app === "" && title === "" ? null : { app: app, title: title, addr: s.addr }
}

// ── store ──

// any file content -> clean items; old items without `kind` are scratch lines, `done` is kept. An item without a
// usable id (missing, empty, or a duplicate) gets a fresh one instead of being dropped: never wipe a line.
function normalize(raw) {
    if (!Array.isArray(raw)) return []
    var out = [], seen = {}
    raw.forEach(function (n, i) {
        if (!n || typeof n !== "object") return
        var text = str(n.text), body = str(n.body)
        if (text.trim() === "" && body.trim() === "") return
        var id = typeof n.id === "string" && n.id !== "" && !seen[n.id] ? n.id : ""
        for (var k = 0; id === ""; k++) { var c = "n_" + num(n.createdAt) + "_r" + i + (k ? "_" + k : ""); if (!seen[c]) id = c }
        seen[id] = true
        var item = {
            id: id, text: text,
            kind: KINDS.indexOf(n.kind) >= 0 ? n.kind : "scratch",
            done: n.done === true, pinned: n.pinned === true, body: body,
            day: DAY_RE.test(str(n.day)) ? n.day : "",
            remindAt: Math.max(0, num(n.remindAt)), fired: n.fired === true,
            createdAt: num(n.createdAt), updatedAt: num(n.updatedAt), doneAt: Math.max(0, num(n.doneAt))
        }
        var src = cleanTag(n.src)
        if (src) item.src = src   // additive: items without a window tag load and save as before
        if (REPEATS.indexOf(n.repeat) >= 0) cleanRepeat(item, n)   // additive too: no repeat key on other items
        out.push(item)
    })
    return out
}

// a repeating item's anchors, kept across advances and snoozes: repeatClock "HH:MM" (its reminder time; a snooze moves
// only this occurrence's remindAt) and, for monthly, repeatDom 1..31 (Jan 31 -> Feb 28 -> Mar 31). Missing: taken from
// remindAt / day the first time.
function cleanRepeat(item, n) {
    item.repeat = n.repeat
    if (CLOCK_RE.test(str(n.repeatClock))) item.repeatClock = n.repeatClock
    else if (item.remindAt > 0) { var t = new Date(item.remindAt); item.repeatClock = pad(t.getHours()) + ":" + pad(t.getMinutes()) }
    if (n.repeat !== "monthly") return
    var dom = num(n.repeatDom)
    if (dom >= 1 && dom <= 31 && dom === Math.floor(dom)) item.repeatDom = dom
    else if (item.day !== "") item.repeatDom = Number(item.day.slice(8))
}

// pinned first, then newest edit first
function sortItems(items) {
    return (Array.isArray(items) ? items : []).slice().sort(function (a, b) {
        if (Boolean(a.pinned) !== Boolean(b.pinned)) return a.pinned ? -1 : 1
        return (Number(b.updatedAt) || 0) - (Number(a.updatedAt) || 0)
    })
}

// over the cap: drop the oldest done scratch lines, as many as the excess (or as there are); a to-do or note is never
// dropped, so the result can still be over the cap
function pruneToCap(items, cap) {
    var list = items || []
    var excess = list.length - cap
    if (excess <= 0) return list
    var cand = list.filter(function (n) { return n.kind === "scratch" && n.done })
    if (!cand.length) return list
    cand.sort(function (a, b) { return (a.updatedAt || 0) - (b.updatedAt || 0) || (a.createdAt || 0) - (b.createdAt || 0) })
    var drop = {}
    cand.slice(0, excess).forEach(function (n) { drop[n.id] = true })
    return list.filter(function (n) { return !drop[n.id] })
}

// over the cap: the oldest done scratch lines go first; a to-do or note is never dropped (ok:false, input unchanged)
function withCap(items, cap) {
    var list = items || []
    if (list.length <= cap) return { items: list, ok: true }
    var pruned = pruneToCap(list, cap)
    return pruned.length > cap ? { items: list, ok: false } : { items: pruned, ok: true }
}

// a mutation's capped list: withCap, except that a change that does not grow the list (a remove, a tick, an edit)
// is never refused over the cap; it prunes what it can. -> { items, ok } (ok:false = refused: NOTES FULL)
function commitList(prev, next, cap) {
    var capped = withCap(next, cap)
    if (capped.ok || (next || []).length > (prev || []).length) return capped
    return { items: pruneToCap(next, cap), ok: true }
}

// update()'s merge of a patch (text, body, kind, day, remindAt, done, pinned) into an item -> the clean item, or null
// (both text and body empty, or nothing changed). Only a text or body edit moves updatedAt (the sort key): ticking,
// pinning or re-kinding an item keeps its place in the list.
function applyPatch(old, patch, now) {
    if (!old || !patch) return null
    var merged = Object.assign({}, old, patch, { id: old.id, updatedAt: old.updatedAt })
    if (typeof patch.text === "string") merged.text = patch.text.trim()
    if (patch.remindAt !== undefined && patch.remindAt !== old.remindAt) merged.fired = false
    if (patch.done !== undefined && (patch.done === true) !== (old.done === true)) merged.doneAt = patch.done === true ? now : 0
    var clean = normalize([merged])[0]
    if (!clean) return null
    var changed = Object.keys(patch).filter(function (k) { return k !== "updatedAt" && k !== "id" && (k === "src" ? JSON.stringify(clean.src || null) !== JSON.stringify(old.src || null) : clean[k] !== old[k]) })
    if (!changed.length) return null
    if (changed.indexOf("text") >= 0 || changed.indexOf("body") >= 0) clean.updatedAt = now
    return clean
}

// ── window tags ──

// a hyprctl client (or the focused window) -> the tag stored on a note / to-do, or null
function cleanSrc(win) {
    if (!win || typeof win !== "object") return null
    return cleanTag({ app: str(win.class) || str(win.initialClass), title: win.title, addr: win.address })
}

var APP_TAILS = ["mozilla firefox", "zen browser", "chromium", "google chrome", "visual studio code"]

// "app · short title": the title loses a trailing " — App" / " - App", is cut at 28 chars with "…"; app is lower-case; "" for none
function srcLabel(src) {
    var s = cleanTag(src)
    if (!s) return ""
    var app = s.app.toLowerCase(), title = s.title
    ;[" \u{2014} ", " - "].forEach(function (sep) {   // a trailing " — App": the class itself, or a well-known app name
        var at = title.lastIndexOf(sep), tail = at > 0 ? title.slice(at + sep.length).toLowerCase() : ""
        if (tail !== "" && ((app !== "" && tail === app) || APP_TAILS.some(function (t) { return tail.indexOf(t) >= 0 }))) title = title.slice(0, at)
    })
    if (Array.from(title).length > 28) title = cut(title, 28) + "\u{2026}"
    return app === "" ? title : title === "" ? app : app + " \xb7 " + title
}

// the items with the ones tagged to `win` (a tag, e.g. cleanSrc of the focused window) first: the same window address,
// then the same app + title, then the rest; each group keeps its order (stable). A `win` without an address (no tag)
// leaves the order unchanged.
function windowFirst(items, win) {
    var list = Array.isArray(items) ? items : []
    var w = cleanTag(win)
    if (!w) return list.slice()
    function rank(n) {
        var s = n && n.src
        if (!s) return 2
        if (s.addr === w.addr) return 0
        return s.app === w.app && s.title === w.title ? 1 : 2
    }
    return list.map(function (n, i) { return { n: n, r: rank(n), i: i } })
        .sort(function (a, b) { return a.r - b.r || a.i - b.i })
        .map(function (e) { return e.n })
}

// a reload from disk: `fired` reminders we already sent stay fired (an outside writer's older copy can't re-arm them)
function keepFired(fresh, mine) {
    var fired = {}
    ;(mine || []).forEach(function (n) { if (n.fired) fired[n.id] = n.remindAt })
    return (fresh || []).map(function (n) { return fired[n.id] === n.remindAt && !n.fired ? Object.assign({}, n, { fired: true }) : n })
}

// time.json's day notes are capped (TimeLogic.MAX_NOTES); a new one past it would push the oldest out
function dayNotesFull(count) { return Number(count) >= TL.MAX_NOTES }

function openTodoCount(items) {
    return (items || []).filter(function (n) { return n.kind === "todo" && !n.done }).length
}

function ofKind(items, kind) { return (items || []).filter(function (n) { return n.kind === kind }) }
function onDay(items, day) { return (items || []).filter(function (n) { return n.day !== "" && n.day === day }) }

function itemDays(items) {
    var seen = {}, out = []
    ;(items || []).forEach(function (n) { if (n.day && !seen[n.day]) { seen[n.day] = true; out.push(n.day) } })
    return out.sort()
}

// ── date words ──

function dayStart(now) { var d = new Date(now); return new Date(d.getFullYear(), d.getMonth(), d.getDate()) }

// first day-of-month `dom` on or after `from` (a Date at midnight); months too short for it are skipped
function nextDom(from, dom) {
    for (var i = 0; i < 14; i++) {
        var c = new Date(from.getFullYear(), from.getMonth() + i, dom)
        if (c.getDate() === dom && c >= from) return c
    }
    return null
}

function validIso(token) {
    if (!DAY_RE.test(token)) return false
    var p = token.split("-").map(Number)
    var d = new Date(p[0], p[1] - 1, p[2])
    return d.getFullYear() === p[0] && d.getMonth() === p[1] - 1 && d.getDate() === p[2]
}

function atClock(dayText, c) {
    var p = dayText.split("-").map(Number)
    return new Date(p[0], p[1] - 1, p[2], c.h, c.m, 0, 0).getTime()
}

// token -> { day, rolls }; rolls = a weekday or day-of-month word whose past time moves to the next occurrence
// (`skipToday` starts the search tomorrow)
function lookup(token, now, skipToday) {
    var t = String(token || "").toLowerCase()
    var today = dayStart(now)
    var from = skipToday ? new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1) : today
    if (t === "today") return { day: dayKeyOf(today), rolls: false }
    if (t === "tomorrow") return { day: dayKeyOf(new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1)), rolls: false }
    if (validIso(t)) return { day: t, rolls: false }
    if (/^\d{1,2}$/.test(t)) {
        var dom = Number(t)
        if (dom < 1 || dom > 31) return { day: "", rolls: true }
        var c = nextDom(from, dom)
        return { day: c ? dayKeyOf(c) : "", rolls: true }
    }
    if (t.length >= 3) {
        for (var wd = 0; wd < 7; wd++) {
            if (WEEKDAYS[wd].indexOf(t) !== 0) continue
            var delta = (wd - from.getDay() + 7) % 7
            return { day: dayKeyOf(new Date(from.getFullYear(), from.getMonth(), from.getDate() + delta)), rolls: true }
        }
    }
    return { day: "", rolls: false }
}

// "fri" | "13" | "today" | "2026-12-20" -> "yyyy-MM-dd" (the next such day, today included) or ""
function resolveDay(token, now) { return lookup(token, now, false).day }

function dayLabel(day) {
    var p = day.split("-").map(Number)
    var d = new Date(p[0], p[1] - 1, p[2])
    return WEEKDAYS[d.getDay()].slice(0, 3).toUpperCase() + " " + d.getDate() + " " + MONTHS[d.getMonth()]
}

// ── capture grammar ──

function fail(error) { return { ok: false, kind: "scratch", text: "", day: "", clock: "", remindAt: 0, repeat: "", hint: error === "EMPTY" ? "" : "[!] " + error, error: error } }

// "[] call dentist @fri 14:30" -> what Enter will store. mode: "line" | "todo" | "note"; `[] ` forces a to-do;
// `@word` (+ optional HH:MM) dates it; an @word that is no date stays plain text. A repeat word (@daily, @every-tue ..)
// makes a repeating to-do due on its first match from today (a clock already passed today: the next match); it allows
// no other date word on the line (ONE DATE PER LINE).
function parseCapture(text, mode, now) {
    var s = String(text || "")
    var kind = mode === "todo" ? "todo" : mode === "note" ? "note" : "scratch"
    var pre = s.match(/^\s*\[\]\s?/)
    if (pre) { kind = "todo"; s = s.slice(pre[0].length) }
    var day = "", clock = "", remindAt = 0, rolls = false
    var toks = [], re = /(^|\s)@([A-Za-z0-9-]+)(?=\s|$)/g, m
    while ((m = re.exec(s))) toks.push(m)
    var reps = toks.filter(function (t) { return repeatToken(t[2]) !== "" })
    var rep = reps.length ? repeatToken(reps[0][2]) : ""
    if (rep && toks.filter(function (t) { return repeatToken(t[2]) !== "" || lookup(t[2], now, false).day !== "" }).length > 1) return fail("ONE DATE PER LINE")
    var tok = rep ? reps[0] : toks[0]
    if (tok) {
        var info = rep ? null : lookup(tok[2], now, false)
        if (rep || info.day !== "") {
            var start = tok.index, end = tok.index + tok[0].length
            var c = null
            var tail = s.slice(end).match(/^\s+(\d{1,2}[:.h]?\d{2})(?=\s|$)/)
            if (tail) { c = TL.parseClock(tail[1]); if (c) end += tail[0].length }
            if (rep) { kind = "todo"; info = { day: dayKeyOf(seekRepeat(rep, anchorOf(dayStart(now), 0), dayStart(now), c, now)), rolls: true } }
            else if (c && info.rolls && atClock(info.day, c) <= now) info = lookup(tok[2], now, true)
            day = info.day
            rolls = info.rolls
            if (c) { clock = pad(c.h) + ":" + pad(c.m); remindAt = atClock(day, c) }
            s = (s.slice(0, start) + " " + s.slice(end)).replace(/\s+/g, " ")
        }
    }
    s = s.trim()
    if (s === "") return fail("EMPTY")
    if (remindAt > 0 && remindAt <= now) return fail("TIME HAS PASSED")
    var hint = kind.toUpperCase()
    if (day) hint += " \xb7 " + dayLabel(day) + (clock ? " " + clock : "")
    if (rep) hint += " \xb7 " + repeatLabel(rep)
    return { ok: true, kind: kind, text: s, day: day, clock: clock, remindAt: remindAt, repeat: rep, hint: hint, error: "" }
}

// ── repeating to-dos ──

// "daily" | "every-tue" (any case) -> a REPEATS value; "" for anything else ("fri" alone is a one-off date)
function repeatToken(token) {
    var t = String(token || "").toLowerCase()
    if (t.indexOf("every-") === 0) return REPEATS.indexOf(t.slice(6)) >= 4 ? t.slice(6) : ""
    var i = REPEATS.indexOf(t)
    return i >= 0 && i < 4 ? t : ""
}

// the list rows' marker: "\u{21bb} DAILY", "\u{21bb} TUE"; "" when not repeating
function repeatLabel(r) { return REPEATS.indexOf(r) >= 0 ? "\u{21bb} " + r.toUpperCase() : "" }

function anchorOf(d, dom) { return { wd: d.getDay(), dom: dom >= 1 ? dom : d.getDate() } }

// does day d (a Date) match the repeat? anchor { wd, dom }: weekly's weekday, monthly's day (clamped to the month's end)
function repeatHits(r, d, anchor) {
    var wd = d.getDay()
    if (r === "daily") return true
    if (r === "weekdays") return wd >= 1 && wd <= 5
    if (r === "weekly") return wd === anchor.wd
    if (r === "monthly") return d.getDate() === Math.min(anchor.dom, new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate())
    return WEEKDAYS[wd].slice(0, 3) === r
}

// the first day from `from` (a Date at midnight) that matches and, with a clock c {h, m}, whose time is still ahead -> Date | null
function seekRepeat(r, anchor, from, c, now) {
    for (var i = 0; i < 64; i++) {
        var d = new Date(from.getFullYear(), from.getMonth(), from.getDate() + i)
        if (repeatHits(r, d, anchor) && (!c || atClock(dayKeyOf(d), c) > now)) return d
    }
    return null
}

// a repeating item's next occurrence: strictly after its current day and not in the past (missed ones are skipped,
// never stacked) -> { day, remindAt (0 = no reminder) } | null (not repeating)
function nextOccurrence(item, now) {
    if (!item || REPEATS.indexOf(item.repeat) < 0) return null
    var p = DAY_RE.test(str(item.day)) ? item.day.split("-").map(Number) : null
    var base = p ? new Date(p[0], p[1] - 1, p[2]) : dayStart(now)
    var after = new Date(base.getFullYear(), base.getMonth(), base.getDate() + 1), today = dayStart(now)
    var c = null
    if (num(item.remindAt) > 0) {
        var k = CLOCK_RE.test(str(item.repeatClock)) ? item.repeatClock.split(":").map(Number) : null, t = new Date(item.remindAt)
        c = k ? { h: k[0], m: k[1] } : { h: t.getHours(), m: t.getMinutes() }
    }
    var d = seekRepeat(item.repeat, anchorOf(base, num(item.repeatDom)), after > today ? after : today, c, now)
    if (!d) return null
    var key = dayKeyOf(d)
    return { day: key, remindAt: c ? atClock(key, c) : 0 }
}

// ── reminders (items with remindAt; done items stay quiet) ──

function pending(n) { return !n.fired && !n.done && n.remindAt > 0 }

function dueReminders(items, now) {
    return (items || []).filter(function (n) { return pending(n) && n.remindAt <= now })
}

function markFired(items, ids) {
    return (items || []).map(function (n) { return ids.indexOf(n.id) >= 0 ? Object.assign({}, n, { fired: true }) : n })
}

// ── reminder actions (the toast's Done / Snooze buttons) ──

var SNOOZE_MS = 10 * 60 * 1000

// the toast summary: "Reminder", plus " · app · title" when the item carries a window tag
function reminderTitle(item, base) {
    var l = srcLabel(item && item.src)
    return l ? base + " \xb7 " + l : base
}

// the update() patch for each button: Done ticks the item (null when it is already done) or, when it repeats, moves it
// on to its next occurrence (still open, re-armed); Snooze re-arms it 10 min on (this occurrence only)
function donePatch(item, now) {
    if (!item || item.done) return null
    var next = nextOccurrence(item, now)
    return next ? { done: false, day: next.day, remindAt: next.remindAt, fired: false } : { done: true }
}
function snoozePatch(item, now) { return item ? { remindAt: now + SNOOZE_MS, fired: false } : null }

// what notify-send printed on stdout (the chosen action's name) -> "done" | "snooze" | "" (dismissed, or unreadable)
function reminderAnswer(out) {
    var a = String(out === undefined || out === null ? "" : out).trim()
    return a === "done" || a === "snooze" ? a : ""
}

// a parked side-editor draft { title, body } -> one line (for the new-note field when its note is gone)
function draftText(d) {
    if (!d) return ""
    return [d.title, d.body].map(oneLine).filter(function (s) { return s !== "" }).join(" ")
}

// the next reminder still to fire -> { id, at } | null
function nextReminder(items, now) {
    var best = null
    ;(items || []).forEach(function (n) {
        if (pending(n) && n.remindAt > now && (!best || n.remindAt < best.at)) best = { id: n.id, at: n.remindAt }
    })
    return best
}

// ── stage: editor and day ribbon ──

// the editor's title + body -> the update() patch, or null when both are empty (never written over an item).
// An empty title takes the body's first non-empty line.
function editorPatch(title, body) {
    var b = str(body), t = str(title).trim()
    if (t === "") t = (b.split("\n").filter(function (l) { return l.trim() !== "" })[0] || "").trim()
    return t === "" ? null : { text: t, body: b }
}

// the ribbon's 14 day keys: from today - 3, moved by offset days (the arrows step 7)
function ribbonDays(today, offset) {
    var p = today.split("-").map(Number), out = []
    for (var i = 0; i < 14; i++) out.push(dayKeyOf(new Date(p[0], p[1] - 1, p[2] - 3 + offset + i)))
    return out
}

// ms from now to the next local midnight
function msToMidnight(now) {
    var d = new Date(now)
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime() - now
}

// leaving the editor: flush state "ok" | "empty" (both fields empty: nothing written) | "refused" (the store said no).
// allowDiscard = Esc; armed = Esc already pressed in this fault. -> "close" | "stay" | "discard"
function leaveAction(state, allowDiscard, armed) {
    if (state !== "refused") return "close"
    return allowDiscard && armed ? "discard" : "stay"
}

// ── Notes Side ──

// the side panel's rect, in screen coordinates. win {x,y,w,h} (the focused window) or null; screen {x,y,w,h,top}
// (top = where the free area starts, below the bar); opts {w, gap, minH}. Beside the window on the right, else the
// left, else inside its right edge; height follows the window within [minH, free height]; never under the bar.
function sidePlacement(win, screen, opts) {
    var w = num(opts && opts.w) || 340, gap = opts && opts.gap !== undefined ? num(opts.gap) : 8, minH = num(opts && opts.minH) || 320
    var sx = num(screen.x), sw = num(screen.w)
    var top = Math.max(num(screen.y), num(screen.top)), bottom = num(screen.y) + num(screen.h)
    var free = Math.max(0, bottom - top)
    function fitX(x) { return Math.max(sx, Math.min(x, sx + sw - w)) }
    if (!win) {
        var h0 = Math.min(free, Math.max(minH, Math.round(free * 0.7)))
        return { x: fitX(sx + sw - w - gap), y: top + Math.round((free - h0) / 2), w: w, h: h0, side: "right" }
    }
    var h = Math.min(free, Math.max(minH, num(win.h)))
    var y = Math.max(top, Math.min(num(win.y), bottom - h))
    var c = sideColumn(win, sx, sw, w, gap)
    return { x: c.x, y: y, w: w, h: h, side: c.side }
}

// the column a panel of width w takes beside win: right of it, else left, else inside its right edge. fitX: a window
// partly off the screen must not take the panel with it
function sideColumn(win, sx, sw, w, gap) {
    var wx = num(win.x), ww = num(win.w)
    function fitX(x) { return Math.max(sx, Math.min(x, sx + sw - w)) }
    if (wx + ww + gap + w <= sx + sw) return { x: fitX(wx + ww + gap), side: "right" }
    if (wx - gap - w >= sx) return { x: fitX(wx - gap - w), side: "left" }
    return { x: fitX(wx + ww - w), side: "inside" }
}

// the quick-capture box's rect: a compact panel (opts.h high, not the window's height) at the window's top edge on the
// same side the side panel would take; no window: the screen's top-right corner under the bar. Same args as sidePlacement.
function capturePlacement(win, screen, opts) {
    var w = num(opts && opts.w) || 340, gap = opts && opts.gap !== undefined ? num(opts.gap) : 8
    var sx = num(screen.x), sw = num(screen.w)
    var top = Math.max(num(screen.y), num(screen.top)), bottom = num(screen.y) + num(screen.h)
    var h = Math.min(Math.max(0, bottom - top), Math.max(1, num(opts && opts.h)))
    if (!win) return { x: Math.max(sx, sx + sw - w - gap), y: Math.min(top + gap, bottom - h), w: w, h: h, side: "right" }
    var c = sideColumn(win, sx, sw, w, gap)
    return { x: c.x, y: Math.max(top, Math.min(num(win.y), bottom - h)), w: w, h: h, side: c.side }
}

// the Notes Side's tracked window (a hyprctl client) as a rect in the frame's coordinates, or null when the panel has
// lost it: closed (null), unmapped or hidden, off this screen, or on a workspace not shown — another workspace now active
// on this monitor, or a special workspace (a drop-down terminal) its monitor no longer shows (specialShown). The panel
// then sits at the screen's right edge (sidePlacement(null, ...)), never mid-screen over another window.
// ctx: { originX, originY (the monitor's origin), screen {x,y,w,h}, monitorId (-1 = any), active (activewindow),
//        activeWs (activeworkspace: the focused monitor's), monitors (hyprctl monitors, same snapshot; optional) }
function sideTargetRect(c, ctx) {
    if (!c || !c.at || !c.size || c.mapped === false || c.hidden) return null
    var r = { x: num(c.at[0]) - num(ctx.originX), y: num(c.at[1]) - num(ctx.originY), w: num(c.size[0]), h: num(c.size[1]) }
    var s = ctx.screen
    if (s && (r.x + r.w <= num(s.x) || r.x >= num(s.x) + num(s.w) || r.y + r.h <= num(s.y) || r.y >= num(s.y) + num(s.h))) return null
    var ws = c.workspace
    if (ws && ws.id !== undefined) {
        if (num(ws.id) < 0) {
            if (!specialShown(c, ws, ctx)) return null
        } else {
            var a = ctx.activeWs, mine = a && a.id !== undefined && (!(num(ctx.monitorId) >= 0) || num(a.monitorID) === num(ctx.monitorId))
            if (mine && num(a.id) > 0 && num(a.id) !== num(ws.id)) return null
        }
    }
    return r
}

// a special-workspace (drop-down) window shows while its monitor shows that special workspace (the snapshot's monitors);
// a feed without monitors falls back to "the focused window is on it"
function specialShown(c, ws, ctx) {
    var mons = Array.isArray(ctx.monitors) ? ctx.monitors : []
    if (!mons.length) {
        var aw = ctx.active && ctx.active.workspace
        return !!aw && num(aw.id) === num(ws.id)
    }
    var mid = c.monitor !== undefined && num(c.monitor) >= 0 ? num(c.monitor) : -1
    return mons.some(function (m) {
        var sw = m && m.specialWorkspace
        if (!sw || !(mid < 0 || num(m.id) === mid)) return false
        return sw.id !== undefined ? num(sw.id) === num(ws.id) : !!sw.name && sw.name === ws.name   // newer feeds: name only
    })
}

// the scratchpad's one-time seed (notes-pad.txt missing): every scratch line's text, oldest first, newest last
function padSeed(items) {
    return (Array.isArray(items) ? items : [])
        .filter(function (n) { return n && n.kind === "scratch" && String(n.text || "") !== "" })
        .map(function (n, i) { return { t: String(n.text), at: num(n.createdAt) || num(n.updatedAt), i: i } })
        .sort(function (a, b) { return a.at - b.at || a.i - b.i })
        .map(function (n) { return n.t })
        .join("\n")
}

// the to-do list the panel shows: open to-dos newest first, and the ones ticked today (latest tick first). Items from
// before doneAt existed fall back to updatedAt.
function todoRows(items, now) {
    var list = (Array.isArray(items) ? items : []).filter(function (n) { return n && n.kind === "todo" })
    var from = dayStart(now).getTime()
    var d0 = dayStart(now)
    var to = new Date(d0.getFullYear(), d0.getMonth(), d0.getDate() + 1).getTime()
    function ticked(n) { return n.doneAt > 0 ? n.doneAt : num(n.updatedAt) }
    var open = list.filter(function (n) { return !n.done }).sort(function (a, b) { return num(b.createdAt) - num(a.createdAt) || num(b.updatedAt) - num(a.updatedAt) })
    var doneToday = list.filter(function (n) { return n.done && ticked(n) >= from && ticked(n) < to })
        .sort(function (a, b) { return ticked(b) - ticked(a) })
    return { open: open, doneToday: doneToday }
}
