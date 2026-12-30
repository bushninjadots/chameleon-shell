.pragma library
// WindowFocusRules — what WindowFocusOverlay draws (docs/reviews/chameleon-frames-audit.md WF-01, RW-2, RW-3).
// Pure, checked by tools/frames-check.mjs.

// geometry = ShellState.geometry; lineless = ShellState.windowLineless: no frames, whatever is saved
function modes(geometry, lineless) {
    if (lineless) return { active: "none", unfocused: "none", showUnfocused: false, showTab: false }
    var fc = (geometry && geometry.frame) || {}, wf = (geometry && geometry.windowFocus) || {}
    var leg = wf.mode || "hairline"
    var active = fc.activeFrameMode || leg
    if (active === "brackets" || active === "clamps") active = "hairline"   // corner brackets were removed (2026-12-03)
    // one switch for unfocused windows: the frame block's own mode
    var unfocused = fc.unfocusedFrameMode !== undefined ? fc.unfocusedFrameMode : "none"
    if (unfocused === "ticks") unfocused = "hairline"
    return {
        active: active,
        unfocused: unfocused,
        showUnfocused: unfocused !== "none",
        showTab: fc.showFrameTab === true,             // nameplate + class chip: opt-in
    }
}

// the line around the focused window: { role, alpha } for Theme.namedColor. The overlay draws it; with the overlay off it
// is Hyprland's own border. The screen frame's "Match windows" reads this too, so the two can't drift apart.
function line(geometry) {
    var g = geometry || {}, m = modes(g).active
    if (m === "none") {
        var hb = (g.hyprBorder || {}).active || "auto"
        return { role: hb === "auto" || hb === "none" ? "rim" : hb, alpha: 0.93 }
    }
    var own = (g.windowFocus || {}).color || ""
    return { role: own || "rim", alpha: !own && m === "hairline" ? 0.6 : 1 }
}

// geometry.frame.litEdge, complete: a lit line along the focused window's edge ("all" = every edge)
function litEdge(geometry) {
    var c = ((geometry && geometry.frame) || {}).litEdge || {}
    var num = function (v, fallback) { return v !== undefined && isFinite(Number(v)) ? Number(v) : fallback }
    var edge = c.edge || "bottom"
    return { on: c.enabled === true, edges: edge === "all" ? ["bottom", "top", "left", "right"] : [edge], glow: num(c.glow, 6),
             thickness: num(c.thickness, 2), inset: num(c.inset, 16), showUnfocused: c.showUnfocused === true,
             music: c.music === true, color: c.color || "window" }
}

// windows that ask for attention: Hyprland's "urgent" event names one, focusing or closing it answers, and the
// focused one needs no reminder. Same object back when nothing changed. Events name windows without "0x", clients with it.
function bareAddress(a) { return String(a || "").replace(/^0x/, "") }
function urgentAfter(urgent, eventName, data, focused) {
    var a = bareAddress(String(data || "").split(",")[0]), had = urgent[a] === true
    var next = eventName === "urgent" ? a !== bareAddress(focused) : eventName === "activewindowv2" || eventName === "closewindow" ? false : had
    if (!a || next === had) return urgent
    var out = Object.assign({}, urgent)
    if (next) out[a] = true; else delete out[a]
    return out
}

// only true fullscreen (Hyprland 0.57 clients[].fullscreen 2) hides frames; maximized (1) keeps them
function hidesFrames(clients, wsId) {
    for (var i = 0; i < (clients || []).length; i++) {
        var c = clients[i]
        if (onWorkspace(c, wsId) && (c.fullscreen || 0) >= 2) return true
    }
    return false
}

// the lowest bottom edge of anything above r (windows overlapping it horizontally, else the bar)
function obstacleAbove(r, wins, barBottom) {
    var best = barBottom
    for (var i = 0; i < (wins || []).length; i++) {
        var o = wins[i]
        if (!o || o === r || (o.x === r.x && o.y === r.y && o.w === r.w && o.h === r.h)) continue
        var bottom = o.y + o.h
        if (bottom <= r.y && o.x < r.x + r.w && o.x + o.w > r.x && bottom > best) best = bottom
    }
    return best
}

// windows on the workspace that get a frame: while one is maximized, the tiled windows behind it are covered,
// so only the maximized window and floating windows (above it) are framed
function framedClients(clients, wsId) {
    var on = (clients || []).filter(function (c) { return onWorkspace(c, wsId) })
    var maxed = on.some(function (c) { return (c.fullscreen || 0) === 1 })
    return maxed ? on.filter(function (c) { return (c.fullscreen || 0) === 1 || c.floating === true }) : on
}

// tiled geometry changes arrive as Hyprland events; only a floating window being dragged sends none. A drag focuses
// its window first, so this is the one window worth watching, or null
function dragCandidate(wins) { return (wins || []).find(function (w) { return w && w.floating === true && w.focused === true }) || null }

// chips sit above the frame in the gap; if the frame hugs the bar there is no room, and they are hidden —
// never drawn inside the window over its content
function chipPlacement(frameTop, barBottom, chipH) {
    return frameTop - barBottom >= chipH + 3 ? "above" : "hidden"
}

// WF-06: Hyprland's special workspace (scratchpad, negative id) covers the regular one while open
// (0.57 identifies a special workspace by name, "special:<name>", with no id)
function frameWorkspace(regularId, specialName) { return specialName ? specialName : regularId }

// a client's workspace is the framed one: normal workspaces by id, special ones by name
function onWorkspace(c, key) {
    var w = c && c.workspace
    if (!w) return false
    return typeof key === "string" ? w.name === key : w.id === key
}

// WF-09: a tiled window's frame stays in its own half of the gap; floating windows have room for the full pad
function effectivePad(pad, gapsIn, floating) {
    if (floating) return pad
    return Math.min(pad, Math.max(1, (Number(gapsIn) || 0) - 1))
}

// WF-04: a round frame is concentric with Hyprland's window corner (rounding + pad, capped);
// chamfered or unlinked frames keep the radius they were given
function frameRadius(hyprRounding, pad, linked, chamfer, given) {
    if (!linked || chamfer > 0) return given
    var r = Number(hyprRounding) || 0
    return r > 0 ? Math.min(r + pad, 24) : 0
}

// WF-07: clients report goal geometry while Hyprland is still animating (moves, workspace slides), so frames would
// arrive early and "swim". Events that move windows hide the frames for the animation's length (Hypr.qml maps
// speed s to an animation of round(5/s) deciseconds); focus changes don't move anything and keep them.
var MOVES = ["workspacev2", "movewindowv2", "openwindow", "closewindow", "changefloatingmode", "fullscreen"]
function settleMs(eventName, animations) {
    var a = animations || {}
    if (a.enabled === false || MOVES.indexOf(eventName) === -1) return 0
    var sp = Math.max(0.3, Math.min(2.0, Number(a.speed) || 1.0))
    return Math.max(1, Math.round(5 / sp)) * 100
}

// WF-06 / WF-17: rects (screen-local, like wins) the frame layer is masked with. A floating window that overlaps another
// window's frame band is above it in Hyprland, so the frame must not draw over it; a window that runs past the screen
// edge (scrolling layout) gets that side left open instead of a fake closed edge. Empty = no mask (zero cost).
function frameHoles(wins, pad, screenW, screenH) {
    var out = [], list = wins || [], edge = 4
    for (var i = 0; i < list.length; i++) {
        var f = list[i]
        if (!f || !f.floating) continue
        for (var j = 0; j < list.length; j++) {
            var t = list[j]
            if (!t || t === f || t.floating) continue
            if (f.x < t.x + t.w + pad && f.x + f.w > t.x - pad && f.y < t.y + t.h + pad && f.y + f.h > t.y - pad) {
                out.push({ x: f.x, y: f.y, w: f.w, h: f.h }); break
            }
        }
    }
    for (var k = 0; k < list.length; k++) {
        var s = list[k]
        if (!s) continue
        var y0 = s.y - pad - 2, hh = s.h + 2 * pad + 4
        if (s.x + s.w > screenW) out.push({ x: screenW - edge, y: y0, w: edge, h: hh })
        if (s.x < 0) out.push({ x: 0, y: y0, w: edge, h: hh })
    }
    return out
}
