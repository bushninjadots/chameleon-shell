.pragma library
// WindowFocusRules — what WindowFocusOverlay draws (docs/reviews/chameleon-frames-audit.md WF-01, RW-2, RW-3).
// Pure, checked by tools/frames-check.mjs.

// geometry = ShellState.geometry, hud = ShellState.hud
function modes(geometry, hud) {
    var fc = (geometry && geometry.frame) || {}, wf = (geometry && geometry.windowFocus) || {}
    var leg = wf.mode || "hairline"
    var active = fc.activeFrameMode || (leg === "clamps" ? "brackets" : leg)
    // one switch for unfocused windows: the frame block's own mode; legacy multiWindow only when the block has none
    var unfocused = fc.unfocusedFrameMode !== undefined ? fc.unfocusedFrameMode : ((hud && hud.multiWindow === true) ? "ticks" : "none")
    return {
        active: active,
        unfocused: unfocused,
        showUnfocused: unfocused !== "none",
        showTab: fc.showFrameTab === true,             // nameplate + class chip: opt-in
        showCoords: fc.showFrameCoords === true        // W×H / XP readout: opt-in
    }
}

// only true fullscreen (Hyprland 0.57 clients[].fullscreen 2) hides frames; maximized (1) keeps them
function hidesFrames(clients, wsId) {
    for (var i = 0; i < (clients || []).length; i++) {
        var c = clients[i]
        if (c && c.workspace && c.workspace.id === wsId && (c.fullscreen || 0) >= 2) return true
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
    var on = (clients || []).filter(function (c) { return c && c.workspace && c.workspace.id === wsId })
    var maxed = on.some(function (c) { return (c.fullscreen || 0) === 1 })
    return maxed ? on.filter(function (c) { return (c.fullscreen || 0) === 1 || c.floating === true }) : on
}

// tiled geometry changes arrive as Hyprland events; only a floating window being dragged sends none, so poll only then
function needsPolling(wins) { return (wins || []).some(function (w) { return w && w.floating === true }) }

// chips sit above the frame in the gap; if the frame hugs the bar there is no room, and they are hidden —
// never drawn inside the window over its content
function chipPlacement(frameTop, barBottom, chipH) {
    return frameTop - barBottom >= chipH + 3 ? "above" : "hidden"
}
