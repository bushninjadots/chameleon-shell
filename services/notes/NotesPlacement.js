.pragma library

// NotesPlacement — pure placement, ribbon and to-do row helpers for the notes surfaces: the day ribbon, the midnight
// tick, the editor's leave rule, where Notes Side and quick capture sit beside a window, the scratchpad seed and the
// side to-do rows. NotesLogic.js forwards to these (callers keep using N.*). Checked by tools/notes-check.mjs.

function num(v) { var n = Number(v); return isFinite(n) ? n : 0 }
function pad(n) { return (n < 10 ? "0" : "") + n }
function dayKeyOf(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
function dayStart(now) { var d = new Date(now); return new Date(d.getFullYear(), d.getMonth(), d.getDate()) }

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

// Side panel rect in screen coords: win {x,y,w,h} or null; screen {x,y,w,h,top}; opts {w, gap, minH}.
// Placed right of win, else left, else inside right edge; clamped inside [top, bottom].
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

// Tracked hyprctl client as a rect in frame coords, or null when closed, hidden, off-screen, or on an inactive workspace.
// ctx: { originX, originY, screen {x,y,w,h}, monitorId, active, activeWs, monitors }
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
