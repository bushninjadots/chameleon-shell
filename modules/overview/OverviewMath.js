.pragma library

// OverviewMath — pure layout for the workspace overview (port of the pen.dev sandbox switcher): which windows sit on a
// workspace, their rectangles scaled into a miniature, card metrics, the open/close stagger curve, which workspaces a monitor shows and their names.

function clamp01(x) { return Math.max(0, Math.min(1, Number(x) || 0)) }
function easeOut(x) { const t = clamp01(x); return 1 - Math.pow(1 - t, 3) }
// one element's eased 0..1 reveal on the shared open clock (design ms): it starts after delay and lasts dur
function phase(clock, delay, dur) { return dur > 0 ? easeOut((clock - delay) / dur) : (clock > 0 ? 1 : 0) }
function pad2(n) { return String(n).padStart(2, "0") }
function wrap(i, n) { return n > 0 ? ((i % n) + n) % n : 0 }

function wsOf(c) { return c && c.workspace ? c.workspace.id : -1 }
// windows on one workspace, back to front: a lower focusHistoryID was focused more recently, so it draws on top
function windowsOn(clients, wsId) {
    const out = (clients || []).filter(c => wsOf(c) === wsId && c.mapped !== false)
    out.sort((a, b) => Number(b.focusHistoryID || 0) - Number(a.focusHistoryID || 0))
    return out
}
function scaleOf(screen, width) { return screen && screen.w > 0 ? width / screen.w : 0 }
function miniHeight(screen, width) { return screen && screen.w > 0 ? Math.round(screen.h * width / screen.w) : 0 }

// sandbox window corner token c(0, 22, 0, 6) scaled like the miniature (never below 0.3 so small thumbs keep a cut)
function miniRects(clients, wsId, screen, width) {
    const k = scaleOf(screen, width), f = Math.max(k, 0.3), out = []
    if (!(k > 0)) return out
    // Hyprland keeps floating windows above the tiles whichever had focus last (and a fullscreen one above both)
    const layer = c => (Number(c.fullscreen) > 0 ? 2 : c.floating === true ? 1 : 0)
    const wins = windowsOn(clients, wsId).map((c, i) => ({ c: c, i: i })).sort((a, b) => layer(a.c) - layer(b.c) || a.i - b.i).map(e => e.c)
    for (let i = 0; i < wins.length; i++) {
        const c = wins[i], at = c.at || [0, 0], size = c.size || [0, 0]
        const full = c.fullscreen === true || Number(c.fullscreen) > 0
        const rx = full ? 0 : Number(at[0]) - screen.x, ry = full ? 0 : Number(at[1]) - screen.y
        const rw = full ? screen.w : Number(size[0]), rh = full ? screen.h : Number(size[1])
        out.push({
            addr: String(c.address || ""), title: String(c.title || c.class || ""), cls: String(c.class || ""),
            x: rx * k, y: ry * k, w: Math.max(8, rw * k), h: Math.max(6, rh * k), z: i,
            hidden: c.hidden === true, floating: c.floating === true, tr: 22 * f, bl: 6 * f
        })
    }
    return out
}
// work area (screen minus the bars' reserved edges) as a dashed zone inside the miniature
function zoneRect(screen, width, reserved) {
    const r = Array.isArray(reserved) && reserved.length === 4 ? reserved : [0, 0, 0, 0], k = scaleOf(screen, width)
    return { x: r[0] * k, y: r[1] * k, w: Math.max(0, (screen.w - r[0] - r[2]) * k), h: Math.max(0, (screen.h - r[1] - r[3]) * k) }
}
function stageWidth(sw, sh) { return sh > 0 ? Math.round(Math.min(sw * 0.52, sh * 0.48 * (sw / sh))) : 0 }
function thumbWidth(sw, n) { return n > 0 ? Math.max(60, Math.round(Math.min(168, (sw * 0.8 - (n - 1) * 12) / n))) : 0 }

// Bar overview cards. strip = one shallow row (~226x166 at 1920), pins = a compact 5-wide grid bay (~262x196).
// The miniature keeps the screen's aspect in both; the chrome around it differs (10px strip, 12px pins).
function stripMetrics(screen) {
    const sw = screen && screen.w > 0 ? Number(screen.w) : 1920
    const sh = screen && screen.h > 0 ? Number(screen.h) : 1080
    const h = Math.round(Math.max(128, Math.min(180, sh * 0.154)))
    const miniH = h - 50                       // header + footer + card padding
    const miniW = Math.round(miniH * sw / sh)
    return { h: h, miniH: miniH, miniW: miniW, w: miniW + 20, pad: 10 }
}
function pinMetrics(screen, requestedWidth) {
    const sw = screen && screen.w > 0 ? Number(screen.w) : 1920
    const sh = screen && screen.h > 0 ? Number(screen.h) : 1080
    const w = Math.floor(Math.max(104, Number(requestedWidth) || 188))
    const miniW = Math.max(80, w - 20)
    const miniH = Math.round(miniW * sh / sw)
    return { h: miniH + 44, miniH: miniH, miniW: miniW, w: w, pad: 10 }
}
function cardMetrics(screen, style, requestedWidth) { return style === "pins" ? pinMetrics(screen, requestedWidth) : stripMetrics(screen) }
function rowWidth(n, screen, gap) {
    const m = stripMetrics(screen), g = gap === undefined ? 8 : gap
    return n > 0 ? n * m.w + (n - 1) * g : 0
}
function gridCols(n, screen, availW, gap, minCardWidth) {
    const m = pinMetrics(screen, minCardWidth || 188), g = gap === undefined ? 12 : gap
    const fit = Math.floor((Math.max(0, availW) + g) / (m.w + g))
    return Math.max(1, Math.min(5, n || 1, Math.max(1, fit)))
}
function gridWidth(cols, screen, gap, cardWidth) {
    const m = pinMetrics(screen, cardWidth || 188), g = gap === undefined ? 12 : gap
    return cols > 0 ? cols * m.w + (cols - 1) * g : 0
}
function gridHeight(n, cols, screen, gap, cardWidth) {
    const m = pinMetrics(screen, cardWidth || 188), g = gap === undefined ? 12 : gap
    const rows = cols > 0 ? Math.ceil(n / cols) : 0
    return rows > 0 ? rows * m.h + (rows - 1) * g : 0
}

// Hyprland.workspaces.values → [{ id, name, mon }] (mon: the monitor id, undefined when unknown)
function wsEntries(values) {
    const out = []
    for (const w of values || []) {
        if (!w || !(w.id > 0)) continue
        const mon = w.monitor && typeof w.monitor === "object" ? w.monitor.id : w.monitor
        out.push({ id: w.id, name: String(w.name || ""), mon: mon })
    }
    return out
}
// the n workspaces one monitor shows: its own (a window around the active one when it has more than n), padded with the
// lowest ids no monitor uses, sorted by id. monId < 0 means "every monitor".
function monitorSlots(entries, monId, activeId, n) {
    const all = entries || [], used = ({})
    for (const w of all) used[w.id] = true
    const own = all.filter(w => monId < 0 || w.mon === undefined || w.mon === null || w.mon === monId)
        .map(w => ({ id: w.id, name: w.name && w.name !== "" ? w.name : String(w.id) }))
    if (activeId > 0 && !own.some(w => w.id === activeId)) { own.push({ id: activeId, name: String(activeId) }); used[activeId] = true }
    own.sort((a, b) => a.id - b.id)
    if (own.length > n) {
        const at = Math.max(0, own.findIndex(w => w.id === activeId))
        const start = Math.max(0, Math.min(own.length - n, at - Math.floor(n / 2)))
        return own.slice(start, start + n)
    }
    for (let id = 1; own.length < n; id++) if (!used[id]) { own.push({ id: id, name: String(id) }); used[id] = true }
    return own.sort((a, b) => a.id - b.id)
}
// a workspace id above every existing and shown one (the "+ NEW" target)
function nextFreeId(entries, shown) {
    let max = 0
    for (const w of (entries || []).concat(shown || [])) if (w.id > max) max = w.id
    return max + 1
}
function indexOfId(list, id) {
    for (let i = 0; i < (list || []).length; i++) if (list[i].id === id) return i
    return -1
}
// a named workspace keeps its name; otherwise the app that was focused there last, else "empty"
function wsName(slot, clients) {
    if (!slot) return ""
    if (slot.name && slot.name !== String(slot.id)) return slot.name.toLowerCase()
    const wins = windowsOn(clients, slot.id)
    if (wins.length) return String(wins[wins.length - 1].class || "").split(".").pop().toLowerCase()
    return "empty"
}
// a miniature rect's stable identity: the window address, else its position in the list
function rectKey(r, i) { return r && r.addr ? r.addr : "#" + i }
