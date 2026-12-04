.pragma library
// PenBar — the shared geometry contract of the pen.dev themed bars (CyberBar, RelayBar, DaybreakBar in both variants).
// They replace the top DynamicBar, so they read their own settings from layout.penBar instead of layout.bars.top:
//   layout.penBar { edge: "top"|"bottom"|"left"|"right", height: px (thickness), inset: px (gap to the screen edge),
//                   length: 0.3..1 (fraction of the edge the bar spans, centred) }
// Every key is optional; an unset key falls back to the look's own value (the sandbox preset numbers below), so
// "reset" in SYS.CFG is ShellState.set("layout", "penBar.<key>", undefined). Pure JS: tools/pen-bars-check.mjs loads it.

// sandbox src/config/presets.js: barThickness / barInset per look; edges each bar can draw on
var LOOKS = {
    cyber:     { height: 40, inset: 0,  min: 32, max: 64,  edges: ["top", "bottom"] },
    relay:     { height: 94, inset: 8,  min: 72, max: 130, edges: ["top", "bottom", "left", "right"] },
    daybreak:  { height: 54, inset: 16, min: 36, max: 80,  edges: ["top", "bottom", "left", "right"] },
    faultline: { height: 76, inset: 24, min: 48, max: 110, edges: ["top", "bottom", "left", "right"] }
}
var EDGES = ["top", "bottom", "left", "right"]

function _num(v, lo, hi, fallback) {
    var n = Number(v)
    if (v === undefined || v === null || v === "" || typeof v === "boolean" || !isFinite(n)) return fallback
    return Math.max(lo, Math.min(hi, n))
}

function look(style) { return LOOKS[style] || LOOKS.daybreak }
function edgesFor(style) { return look(style).edges.slice() }

// layout (ShellState.layout) + style ("cyber" | "relay" | "daybreak" | "faultline") -> resolved geometry
function resolve(layout, style) {
    var L = look(style), p = (layout && layout.penBar) || {}
    var edge = L.edges.indexOf(p.edge) >= 0 ? p.edge : "top"
    return {
        edge: edge,
        vertical: edge === "left" || edge === "right",
        height: Math.round(_num(p.height, L.min, L.max, L.height)),
        inset: Math.round(_num(p.inset, 0, 64, L.inset)),
        length: _num(p.length, 0.3, 1, 1)
    }
}

// PanelWindow anchors for an edge: the bar hugs that edge and spans the two edges beside it
function anchors(edge) {
    return { top: edge !== "bottom", bottom: edge !== "top", left: edge !== "right", right: edge !== "left" }
}
