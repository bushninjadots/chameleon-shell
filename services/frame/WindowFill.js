.pragma library

// WindowFill — is one window alone on a display, and how wide a strip should it leave for the widgets in the screen frame
// (modules/widgets/frame/FramePanels.qml, services/WindowMatch.qml). No state and no Qt; tools/window-match-check.mjs tests it.

var AIR = 14          // px between the widgets and the window: FrameRoom.WINDOW_GAP
var MOST = 0.21       // of the screen, the widest strip
var FILLS = 0.86      // of the room there is: a window this wide and high fills it

function flat(edge) { return edge === "top" || edge === "bottom" }

// the window that has a display to itself, or null. clients: Hyprland's, those seen on it now; o: the frame's opening;
// strip: { edge, size } it already leaves, or null. One in real full screen covers the frame: that is not it
function alone(clients, o, strip) {
    if (clients.some(function (c) { return c.fullscreen === 2 || c.fullscreen === 3 })) return null
    var tiled = clients.filter(function (c) { return c.floating !== true })
    var c = clients.find(function (q) { return q.fullscreen === 1 }) || (tiled.length === 1 ? tiled[0] : null)
    if (!c) return null
    var w = o[2] - o[0] - (strip && !flat(strip.edge) ? strip.size : 0), h = o[3] - o[1] - (strip && flat(strip.edge) ? strip.size : 0)
    return c.size[0] >= w * FILLS && c.size[1] >= h * FILLS ? c : null
}

// with several windows: the first tiled one that always leaves a strip, or null. Not beside one in full screen
function keeper(clients, always) {
    if (clients.some(function (c) { return c.fullscreen >= 2 })) return null
    return clients.find(function (c) { return c.floating !== true && always(c) }) || null
}

// the strip that lets the widgets stay: along the edge most of them live on. homes: FrameRoom.homes; shapes: id → its
// shapes; taken: edges a bar or a rail holds. The others find their own way into it, or fold as they always did
function strip(homes, shapes, o, taken) {
    var best = null
    ;["right", "left", "bottom", "top"].forEach(function (edge) {
        if ((taken || []).indexOf(edge) >= 0) return
        var cap = MOST * (flat(edge) ? o[3] - o[1] : o[2] - o[0]), n = 0, deep = 0
        for (var id in homes) {
            if (homes[id].edge !== edge) continue
            var s = shapes[id].find(function (q) { return q.edges.indexOf(edge) >= 0 && (flat(edge) ? q.h : q.w) <= cap })
            if (!s) continue
            n++; deep = Math.max(deep, flat(edge) ? s.h : s.w)
        }
        if (n > 0 && (!best || n > best.n)) best = { edge: edge, size: Math.round(deep + AIR), n: n }
    })
    return best ? { edge: best.edge, size: best.size } : null
}

// is the pointer pushed against an edge of a W x H display where a widget lives
function pushed(p, W, H, edges) {
    return !!p && ((edges.indexOf("left") >= 0 && p.x <= 1) || (edges.indexOf("right") >= 0 && p.x >= W - 2)
        || (edges.indexOf("top") >= 0 && p.y <= 1) || (edges.indexOf("bottom") >= 0 && p.y >= H - 2))
}
// is it still with them: at an edge, or on one of their rectangles
function stays(p, W, H, edges, rects) {
    return !p || pushed(p, W, H, edges) || rects.some(function (r) { return p.x >= r.x - 30 && p.x <= r.x + r.w + 30 && p.y >= r.y - 30 && p.y <= r.y + r.h + 30 })
}
