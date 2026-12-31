.pragma library

// ApartMath — Settings, taken apart: the seven layers of the desktop, where each one lies in every state, which pages of
// SettingsNav.js belong to it, and the thread of changes. Pure; checked by tools/settings-apart-check.mjs.
// Back to front. open: the page its words start on. h: what you can do on its sheet, unless the sheet says so itself (`hint`) · pages: every page it holds ("tab" = the rest of that tab)
var LAYERS = [
    { v: "machine", t: "System", d: "Locking, privacy, what starts, the mouse, undo. What sits behind the picture.", h: "", open: "system/screen", pages: ["system"] },
    { v: "wall", t: "Wallpaper", d: "Everything takes its colours from here.", h: "", open: "desktop/wallpaper", pages: ["desktop/wallpaper"] },
    { v: "widgets", t: "Widgets", d: "What lies on the desktop, under your windows. Also the dock and the pet.", h: "", open: "desktop/widgets", pages: ["desktop"] },
    { v: "windows", t: "Windows", d: "Where windows go, their borders, corners and the space between them.", h: "", open: "windows/layout", pages: ["windows"] },
    { v: "bar", t: "Bar", d: "The bar itself, what it holds, and the frame around the screen.", h: "", open: "bar/layout", pages: ["bar"] },
    { v: "panels", t: "Panels", d: "What opens and closes: search, controls, music, games.", h: "Click one to turn it over.", open: "panels/launcher", pages: ["panels"] },
    { v: "light", t: "Theme", d: "Colours, text, corners, shadows and motion. It falls on all the rest.", h: "", open: "look/colours", pages: ["look"] }
]
function indexOf(v) { for (var i = 0; i < LAYERS.length; i++) if (LAYERS[i].v === v) return i; return -1 }
// the layer a page belongs to; -1 for HOME, which is about the whole desktop
function layerOf(tab, section) {
    var rest = -1
    for (var i = 0; i < LAYERS.length; i++) {
        if (section && LAYERS[i].pages.indexOf(tab + "/" + section) >= 0) return i
        if (LAYERS[i].pages.indexOf(tab) >= 0) rest = i
        else if (!section && LAYERS[i].open.split("/")[0] === tab && rest < 0) rest = i
    }
    return rest
}

// ── where the sheets lie ────────────────────────────────────────────────────────────────────────────
// A sheet is the whole screen, w × h. In space it is turned by TURN and tipped over by TIP, then lifted by `z`.
var TIP = 63 * Math.PI / 180, TURN = -33 * Math.PI / 180
var N = LAYERS.length

// pose { x, y: the middle · s: scale · tip: 0 flat .. 1 in space · z: lift } -> the 2D matrix of that view
function matrix(p, w, h) {
    var a = TURN * p.tip, b = TIP * p.tip, ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b)
    var m = { a: p.s * ca, b: -p.s * sa, c: p.s * cb * sa, d: p.s * cb * ca }
    m.x = p.x - m.a * w / 2 - m.b * h / 2
    m.y = p.y - m.c * w / 2 - m.d * h / 2 - p.s * sb * p.z
    return m
}
function at(m, x, y) { return { x: m.a * x + m.b * y + m.x, y: m.c * x + m.d * y + m.y } }

// The rooms of the page. W, H: the screen; w, h: a sheet; words: the width of the words beside a sheet;
// labels: the widest label; looks: the width of the list of looks (0 = not shown); stack: of the small list of layers
function rooms(W, H, w, h, words, labels, looks, stack) {
    var narrow = W < 1000, top = 84, foot = 84
    var fw = w * Math.cos(TURN) - h * Math.sin(TURN), fh = (-w * Math.sin(TURN) + h * Math.cos(TURN)) * Math.cos(TIP), rise = Math.sin(TIP)
    var left = looks > 0 ? looks + 48 : 24, right = labels + 72
    var s = Math.max(0.12, Math.min((W - left - right - 16) / fw, (H - top - foot) / (fh + (N - 1) * rise * 0.118 * w), 0.8 * 1440 / w))
    var free = H - top - foot - fh * s
    var gap = Math.max(0.05 * w, Math.min(0.2 * w, free / (N - 1 + 0.6) / rise / s))
    var room = { narrow: narrow, top: top, foot: foot, gap: gap,
        apart: { x: Math.max(left + fw * s / 2, Math.min(W - right - fw * s / 2, W / 2 - 24)), y: top + (H - top - foot) / 2, s: s },
        flat: { x: W / 2, y: H / 2, s: Math.max(W / w, H / h) } }
    if (narrow) {
        var th = Math.round(Math.min(H * 0.36, (W - 32) * h / w, H - top - foot - 400))
        if (th < 90) th = 0                          // no room for the picture: only the words
        room.one = { x: W / 2, y: top + th / 2, s: Math.max(0.001, Math.min((W - 32) / w, th / h)) }
        room.words = { x: 12, y: th ? top + th + 40 : top - 8, w: W - 24, h: Math.max(160, H - top - foot - (th ? th + 40 : -8)) }
        room.stack = 0
    } else {
        room.stack = W >= 1280 ? stack || 168 : 0
        var from = room.stack || 24, wide = W - from - words - 48
        var k = Math.min(wide / w, (H - top - foot - 32) / h)
        room.one = { x: from + wide / 2, y: top + (H - top - foot - 32) / 2, s: k }
        room.words = { x: W - words - 16, y: top - 8, w: words, h: H - top - foot + 8 }
    }
    return room
}

// mode: "flat" (the desktop as it is) | "apart" | "one" (one layer, or the whole desktop when cur is -1)
// -> { x, y, s, tip, z, o: how visible }
function pose(mode, i, cur, hot, room) {
    var v = LAYERS[i].v, hidden = v === "panels" || v === "machine" || v === "light"
    if (mode === "apart") {
        var z = (i - (N - 1) / 2) * room.gap + (hot >= 0 && i > hot ? room.gap * 0.3 : 0) - (hot >= 0 && i < hot ? room.gap * 0.3 : 0)
        return { x: room.apart.x, y: room.apart.y, s: room.apart.s, tip: 1, z: z, o: 1 }
    }
    if (mode === "flat") return { x: room.flat.x, y: room.flat.y, s: room.flat.s, tip: 0, z: 0, o: hidden ? 0 : 1 }
    var p = { x: room.one.x, y: room.one.y, s: room.one.s, tip: 0, z: 0, o: hidden && i !== cur ? 0 : 1 }
    if (cur < 0) return p
    var on = LAYERS[cur].v
    if (i > cur) {                                   // what lies over it goes up and away
        if (on === "windows" && v === "bar") p.o = 0.35
        else { p.y -= room.one.y * 1.5; p.o = 0 }
    }
    if (on === "machine" && i) p.o = 0
    if (on === "windows" && v === "widgets") p.o = 0
    if ((on === "bar" || on === "panels") && (v === "windows" || v === "widgets")) p.o = 0
    if (on === "light" && v === "widgets") p.o = 0
    return p
}
// part of the way from one pose to another
function between(a, b, t) {
    var m = function(p, q) { return p + (q - p) * t }
    return { x: m(a.x, b.x), y: m(a.y, b.y), s: m(a.s, b.s), tip: m(a.tip, b.tip), z: m(a.z, b.z), o: b.o }
}
function same(a, b) { return a.x === b.x && a.y === b.y && a.s === b.s && a.tip === b.tip && a.z === b.z }
// where the lines to the labels start: the right corner of each sheet as it lies when nothing is picked out
function corner(i, hot, room, w, h) { return at(matrix(pose("apart", i, -1, hot, room), w, h), w, h) }
// labels never closer than `least`; the middle one stays
function spread(ys, least) {
    var out = ys.slice(), mid = Math.floor(out.length / 2), i
    for (i = mid - 1; i >= 0; i--) out[i] = Math.max(out[i], out[i + 1] + least)       // back layers are lower on the screen
    for (i = mid + 1; i < out.length; i++) out[i] = Math.min(out[i], out[i - 1] - least)
    return out
}

// does this key start a search? a letter of any alphabet, a digit, or the slash
function starts(t) { return t.length === 1 && (t === "/" || (t >= "0" && t <= "9") || t.toLowerCase() !== t.toUpperCase() || t > "\u00ff") }

// ── the thread of changes ───────────────────────────────────────────────────────────────────────────
var NAMES = [
    ["layout", "look", "A whole look"], ["layout", "bars", "Bar"], ["layout", "shadows", "Shadows"], ["layout", "moduleOverrides", "Bar module"],
    ["layout", "player", "Music player"], ["layout", "inkwell", "Inkwell"], ["layout", "games", "Games"], ["layout", "wallProcedural", "Wallpaper"], ["layout", "wallProceduralParams", "Wallpaper"],
    ["layout", "corners", "Corner"], ["layout", "launcherStyle", "Launcher"], ["layout", "", "Layout"],
    ["geometry", "bezel", "Screen frame"], ["geometry", "frame", "Window frame"], ["geometry", "hyprBorder", "Window border"], ["geometry", "bars", "Bar"], ["geometry", "", "Shape"],
    ["hud", "desktopWidgets", "Widgets"], ["hud", "codingWidgets", "Widgets"], ["hud", "pet", "Desk pet"], ["hud", "dock", "Dock"], ["hud", "sleeper", "Ash"], ["hud", "", "Desktop"],
    ["hypr", "", "Windows"], ["theme", "", "Theme"]
]
var SAID = { gaps_in: "gap between windows", gaps_out: "gap at the edge", gapsOut: "gap", mfact: "the big window", launcherStyle: "style", islandGap: "gap between islands", side: "the lamp", drop: "the lamp" }
function plain(k) { if (SAID[k]) return SAID[k]; return String(k).replace(/[_-]/g, " ").replace(/([a-z])([A-Z])/g, "$1 $2").toLowerCase() }
// a name in capitals, as you would write it: "TASK MANAGER" -> "Task manager"
function sentence(t) { t = String(t); return (t.charAt(0) + t.slice(1).toLowerCase()).replace(/^Usb/, "USB") }
function _value(v) {
    if (v === true) return "on"
    if (v === false) return "off"
    if (typeof v === "number") return String(Math.round(v * 100) / 100)
    return typeof v === "string" && v.length > 0 && v.length <= 18 && !/[\/{]/.test(v) ? plain(v) : ""
}
// what one step of the history changed, in a few words: "Bar: height, 34"
function name(entry, reverse) {
    var c = entry.changes[0], p = c.path, what = ""
    if (entry.changes.some(function (x) { return x.path[0] === "look" })) return "A whole look"
    for (var i = 0; i < NAMES.length && !what; i++) if (NAMES[i][0] === entry.file && (NAMES[i][1] === "" || NAMES[i][1] === p[0])) what = NAMES[i][2]
    if (p[0] === "bars" && entry.file === "layout" && entry.changes.every(function (x) { return x.path.some(function (k) { return ["left", "center", "right", "top", "bottom"].indexOf(k) > -1 && x.path.indexOf(k) > 1 }) })) return "Bar: modules"
    if (p[0] === "shadows" && entry.changes.every(function (x) { return x.path[1] === "edges" || x.path[1] === "lines" })) return "Borders"
    if (entry.changes.length > 3) return (what || "Settings") + ": " + entry.changes.length + " things"
    var leaf = p[p.length - 1], v = _value(reverse ? c.old : c.now)
    if (p[0] === "shadows" && (leaf === "side" || leaf === "drop")) return "Shadows: the lamp"
    if (/^\d+$/.test(leaf) || p[0] === "desktopWidgets" || p[0] === "codingWidgets") return what
    return (what || "Settings") + ": " + plain(leaf) + (v ? ", " + v : "")
}
// the same numbers pulled further; the lamp moves two of them
function _same(a, b) {
    var lamp = function (e) { return e.file === "layout" && e.changes.every(function (c) { return c.path[0] === "shadows" && typeof c.now === "number" }) }
    if (lamp(a) && lamp(b)) return true
    if (!a.changes.every(function (c) { return typeof c.now === "number" || typeof c.now === "undefined" })) return false
    return a.file === b.file && a.changes.length === b.changes.length && a.changes.every(function (c, i) { return c.path.join("/") === b.changes[i].path.join("/") })
}
// a look you did not keep: every value goes back to what it was
function _undoes(b, a) {
    var was = {}
    a.forEach(function (c) { var k = c.path.join("/"); was[k] = k in was ? was[k] : JSON.stringify(c.old) })
    return b.every(function (c) { var k = c.path.join("/"); return k in was && was[k] === JSON.stringify(c.now) })
}
// stack (oldest first) -> [{ n: steps, label }]: one pull of a slider, or one look, is one knot on the thread
function knots(stack) {
    var out = [], last = null
    for (var i = 0; i < stack.length; i++) {
        var e = stack[i], near = last && e.at && last.at ? Math.abs(e.at - last.at) : Infinity
        if (last && (near < 250 || near < 2500 && _same(e, last))) {
            var k = out[out.length - 1]
            k.n++; k.all = k.all.concat(e.changes); k.size += _same(e, last) ? 0 : e.changes.length
            k.label = _same(e, last) ? name(e) : k.size > 6 ? "A whole look" : k.label
        } else out.push({ n: 1, label: name(e), size: e.changes.length, all: e.changes })
        last = e
    }
    for (i = 1; i < out.length; i++) if (out[i].size > 6 && _undoes(out[i].all, out[i - 1].all)) out[i].label = "Back to before the look"
    return out
}
// what the thread shows: at most `most` knots, those around where you are now. now: how many of them are behind you
function thread(undo, redo, most) {
    var past = knots(undo), next = knots(redo.slice().reverse())
    next = next.slice(0, Math.max(0, most))
    past = past.slice(-Math.max(1, most - next.length))
    return { list: past.concat(next), now: past.length }
}
// steps to go from knot `now` to knot `to`: negative = undo
function steps(t, to) {
    var n = 0, i
    for (i = to; i < t.now; i++) n -= t.list[i].n
    for (i = t.now; i < to; i++) n += t.list[i].n
    return n
}

// ── carrying things ─────────────────────────────────────────────────────────────────────────────────
// where along a bar you let go: size: its length, pos: the place on it, mids: { section: [the middle of each thing in it] }
function slot(sections, mids, pos, size) {
    var s = sections[pos < size / 3 ? 0 : pos > size * 2 / 3 ? 2 : 1], at = 0
    // over something already there: that one's section, also when it reaches past its third
    for (var i = 0; i < sections.length; i++) { var m = mids[sections[i]] || []; if (m.length && pos >= m[0] - 1 && pos <= m[m.length - 1] + 1) s = sections[i] }
    var list = mids[s] || []
    while (at < list.length && list[at] < pos) at++
    return { section: s, at: at }
}

// seconds -> where its hand points, in degrees: straight up is never, so an hour and more stay just before it
function handAt(s) { return Math.min(s, 3540) / 10 }
// one minute more or less with the keys; more than the clock can show stays as it is
function minuteBy(s, by) { var m = Math.round(s / 60); return by > 0 && m >= 59 ? s : Math.max(0, Math.min(59, m + by)) * 60 }
// the minute a clock hand points at: 0 straight up
function minuteAt(dx, dy) { return Math.round(((Math.atan2(dy, dx) * 180 / Math.PI + 450) % 360) / 6) % 60 }

// ── where windows would go ──────────────────────────────────────────────────────────────────────────
// how: scrolling | master | dwindle. o: { w, h, inner, outer, top, bottom, left, right: what bars and frame take, column, main, side }
// -> n rectangles, the first one the window you are in
function tiles(how, o, n) {
    var X = o.left + o.outer, Y = o.top + o.outer, W = o.w - o.left - o.right - 2 * o.outer, H = o.h - o.top - o.bottom - 2 * o.outer, out = [], i, g = o.inner
    n = Math.max(1, Math.min(6, n))
    function put(x, y, w, h) {          // shares 0..1 of the room; g on every side that is not the room's own
        out.push({ x: X + x * W + (x > 0.001 ? g : 0), y: Y + y * H + (y > 0.001 ? g : 0),
            w: Math.max(8, w * W - (x > 0.001 ? g : 0) - (x + w < 0.999 ? g : 0)), h: Math.max(8, h * H - (y > 0.001 ? g : 0) - (y + h < 0.999 ? g : 0)) })
    }
    if (n === 1 && how !== "scrolling") put(0, 0, 1, 1)
    else if (how === "scrolling") {
        var c = Math.max(0.1, Math.min(1, o.column))
        if (n === 1) put((1 - c) / 2, 0, c, 1)
        else for (i = 0; i < Math.min(3, n); i++) put([(1 - c) / 2, (1 + c) / 2, (1 - 3 * c) / 2][i], 0, c, 1)
    } else if (how === "master") {
        var m = Math.max(0.1, Math.min(0.9, o.main)), rest = n - 1, flat = o.side === "top" || o.side === "bottom"
        var at0 = o.side === "right" || o.side === "bottom" ? 1 - m : o.side === "center" && rest > 1 ? (1 - m) / 2 : 0
        if (flat) put(0, at0, 1, m); else put(at0, 0, m, 1)
        for (i = 0; i < rest; i++) {
            if (flat) put(i / rest, at0 > 0 ? 0 : m, 1 / rest, 1 - m)
            else if (o.side === "center" && rest > 1) { var l = Math.ceil(rest / 2), left = i < l, k = left ? l : rest - l; put(left ? 0 : (1 + m) / 2, (left ? i : i - l) / k, (1 - m) / 2, 1 / k) }
            else put(at0 > 0 ? 0 : m, i / rest, 1 - m, 1 / rest)
        }
    } else {
        var x = 0, y = 0, w = 1, h = 1
        for (i = 0; i < n; i++) {
            if (i === n - 1) { put(x, y, w, h); break }
            if (w * W >= h * H) { put(x, y, w / 2, h); x += w / 2; w /= 2 } else { put(x, y, w, h / 2); y += h / 2; h /= 2 }
        }
    }
    return out
}

// a picture `near` times as large never leaves an empty edge
function inside(near, x, y, w, h) {
    return { near: near, x: Math.min(0, Math.max(w * (1 - near), x)), y: Math.min(0, Math.max(h * (1 - near), y)) }
}
// the picture made `near` times as large round the point (px, py) of its frame
function zoom(v, near, px, py, w, h) {
    var k = near / v.near
    return inside(near, px - (px - v.x) * k, py - (py - v.y) * k, w, h)
}
