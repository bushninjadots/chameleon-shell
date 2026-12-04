.pragma library

// OverviewMath — pure layout for the workspace overview (port of the pen.dev sandbox switcher): which windows sit on a
// workspace, their rectangles scaled into a miniature, stage/thumb sizes, the open/close stagger curve and slot names.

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
    const wins = windowsOn(clients, wsId)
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

// strip slots: the monitor's workspaces plus one fresh empty workspace to drop a window onto
function slots(wsList) {
    const list = (wsList || []).map(w => ({ id: w.id, name: String(w.name || ""), fresh: false }))
    const max = list.reduce((m, w) => Math.max(m, w.id), 0)
    if (list.length < 10) list.push({ id: max + 1, name: "", fresh: true })
    return list
}
function indexOfId(list, id) {
    for (let i = 0; i < (list || []).length; i++) if (list[i].id === id) return i
    return -1
}
// a named workspace keeps its name; otherwise the app that was focused there last, else "empty" / "new"
function wsName(slot, clients) {
    if (!slot) return ""
    if (slot.name && slot.name !== String(slot.id)) return slot.name.toLowerCase()
    const wins = windowsOn(clients, slot.id)
    if (wins.length) return String(wins[wins.length - 1].class || "").split(".").pop().toLowerCase()
    return slot.fresh ? "new" : "empty"
}
function metaText(n) { return n ? n + (n > 1 ? " windows" : " window") : "empty — drop a window here" }
