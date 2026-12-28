.pragma library
.import "WidgetLayoutMath.js" as WM

// FrameShapes — the sizes a desktop widget may take while it hangs from the screen frame, roomiest first: its own, smaller
// ones, then the layout of its kind that needs the least room (modules/widgets/frame/FramePanels.qml, FrameRoom.js).

// the slim layout of a kind, for when nothing else fits
var SLIM = {
    clock: [["split", 256, 96]], lyrics: [["line", 560, 96]], games: [["strip", 512, 96]], week: [["strip", 560, 112]],
    songs: [["strip", 560, 96]], wiki: [["short", 400, 176]], paper: [["column", 224, 432], ["strip", 512, 112]], github: [["compact", 288, 144]], weather: [["compact", 240, 112]],
    sysactivity: [["rhythm", 288, 128]]
}
// who gets room first when there is not enough for all
var ORDER = ["herdr", "telemetry", "clock", "media", "calendar", "notes"]
function rank(type) { var i = ORDER.indexOf(type); return i < 0 ? ORDER.length : i }

// wide things hang from the top or the bottom, tall ones from the sides, the rest anywhere
function edges(w, h, W, H) {
    var sides = w <= W * 0.4 && !(w > 420 && w > h * 2.2) && w <= h * 4, flat = h <= H * 0.6 && h <= w * 1.8
    return (flat ? ["top", "bottom"] : []).concat(sides || !flat ? ["left", "right"] : [])
}

// agents: { rows, helpers } at work, for the heart monitor. W, H: the frame's opening, px. margin: kept off its corners
function shapes(widget, W, H, margin, agents) {
    var spec = WM.specFor(widget.type), out = [], most = W - margin * 2, tall = H - margin * 2
    var add = function (w, h, style) {
        w = Math.round(Math.min(most, w)); h = Math.round(Math.min(tall, h))
        if (out.some(function (s) { return s.w === w && s.h === h && s.style === style })) return
        out.push({ w: w, h: h, style: style, edges: edges(w, h, W, H) })
    }
    if (widget.type === "herdr" && widget.style === "heart") { hearts(add, W, H, agents || { rows: 0, helpers: 0 }); return out }
    if (widget.type === "visualizer") return visualiser(widget, most, tall)
    var style = widget.style || "";
    [1, 0.84, 0.7].forEach(function (k) { add(Math.max(spec.minW, widget.w * k), Math.max(spec.minH, widget.h * k), style) })
    // an edge somebody dragged it to is fine for it, whatever its shape
    if (widget.edge) out.forEach(function (s) { if (s.edges.indexOf(widget.edge) < 0) s.edges.push(widget.edge) })
    var room = out[out.length - 1];
    (SLIM[widget.type] || []).forEach(function (s) { if (s[1] * s[2] < room.w * room.h) add(s[1], s[2], s[0] || style) })
    return out
}

// the visualiser lies along the top or bottom and stands upright at the sides (VisualizerWidget turns the drawing); a pair of
// those is one size, so neither is the poorer one
function visualiser(w, most, tall) {
    var out = [], thick = Math.min(w.h, 320), style = w.style || "", tier = 0, last = ""
    ;[1, 0.84, 0.7, 0.5, 0.35].forEach(function (k) {
        var len = Math.max(192, w.w * k), t = Math.round(Math.max(112, k < 0.8 ? thick * 0.8 : thick)), key = len + "x" + t
        if (key === last) return
        last = key
        out.push({ w: Math.round(Math.min(most, len)), h: k === 1 ? Math.round(Math.min(tall, w.h)) : t, style: style, edges: ["top", "bottom"], tier: tier })
        out.push({ w: t, h: Math.round(Math.min(tall, len)), style: style, edges: ["left", "right"], tier: tier })
        tier++
    })
    return out
}

// the heart monitor: every agent on its own line, wide or tall, then only the one that needs you
var HEART = { wide: 42, helper: 28, tall: 58, pad: 20, one: [420, 48] }
function hearts(add, W, H, a) {
    var n = Math.max(1, a.rows)
    var wide = Math.min(H * 0.55, HEART.pad + n * HEART.wide + a.helpers * HEART.helper), tall = Math.min(H * 0.8, HEART.pad + n * HEART.tall)
    if (a.rows > 0) {
        if (W >= 900) add(Math.min(640, W * 0.5), wide, "heart")
        add(280, tall, "heart")
    }
    add(HEART.one[0], HEART.one[1], "heart")
}
