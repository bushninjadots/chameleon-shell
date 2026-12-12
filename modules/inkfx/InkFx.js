.pragma library

// InkFx — the Inkform rim effect's numbers, shared by the dropdown terminal (DropInk) and app windows (WindowInk).
// An orb (InkOrb, the search's living C-ring) blooms inside the top of a rectangle, pulls ink dust in from around it,
// and sends ink grains out on curled flights to assemble the rectangle's rim, top centre first, down both sides,
// across the bottom; they settle and fade into the real border. Closing flies the rim back into the orb.
// The grains themselves are drawn on the GPU (InkGrains + components/shaders/ink-grains.vert): every grain's path is
// a closed-form function of its index and the clock, timed on a 1000-unit choreography scaled to the effect's duration.
// With placeIcon() the orb is replaced by the app's icon made of ink dots (the caller hides its InkOrb).

// rect {x,y,width,height}; o: { orbR, orbInset, maxGrains (≤ 1200), dust (≤ 360), dustArea {x,y,width,height}, born }
function make(rect, open, dur, o) {
    o = o || {}
    var cx = rect.x + rect.width / 2, cy = rect.y + (o.orbInset || 30)
    var half = rect.width / 2 + 1 + rect.height + 2 + rect.width / 2 + 1
    var step = Math.max(3.2, half * 2 / (o.maxGrains || 640)), n = Math.floor(half / step)
    var ar = o.dustArea || rect
    return { rect: rect, area: Qt.rect(ar.x, ar.y, ar.width, ar.height), cx: cx, cy: cy, open: open, dur: Math.max(1, dur),
             k: Math.max(1, dur) / 1000, orbR: o.orbR || 22, nHalf: n, step: step, nDust: o.dust || 140, born: o.born || 0 }
}

// the icon floats just above the window's top edge, centred; a window right under the bar (no room above, the bar
// would cover it) gets it tucked just inside its top edge. The shader reads the icon texture itself.
function placeIcon(e) {
    var S = Math.round(e.orbR * 1.8)
    e.cy = e.rect.y >= S + 60 ? e.rect.y - S / 2 - 6 : e.rect.y + S / 2 + 6
    e.hasIcon = true
    return e
}

// the orb blooms fast, holds, folds away at the end; on close it shrinks once the grains are in
// (mirrored in ink-grains.vert orbScale())
function orbScale(e, ms) {
    var u = ms / e.dur
    if (u >= 1) return 0
    return e.open ? (u < 0.15 ? 1 - Math.pow(1 - u / 0.15, 3) : u > 0.78 ? Math.max(0, 1 - (u - 0.78) / 0.22) : 1)
                  : (u < 0.1 ? u / 0.1 : u > 0.7 ? Math.max(0, 1 - (u - 0.7) / 0.3) : 1)
}
