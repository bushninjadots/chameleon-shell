.pragma library

// ContinuousCorner — a rounded corner whose curvature ramps up from the straight edges instead of jumping (a "squircle"
// corner), drop-in for a quarter arc between the same two points. Built from two cubics in the corner's own frame:
// u runs along the entry edge towards the corner point, v along the exit edge. Knot at the midpoint of a superellipse
// of exponent 2.5, (0.7579, 0.2421); the outer controls sit on the edges, so curvature is zero where the curve meets
// them; the knot tangent is 45 degrees and both halves mirror each other about it (C1 at the knot). Exponent 2.5
// keeps the corner's apparent size close to the circular arc it replaces while the ends ease in from the edges.
const K = 0.7579, Q = 2 * K - 1, H = 0.2
const UNIT = [[H, 0], [Q, 0], [K, 1 - K], [1, 1 - Q], [1, 1 - H], [1, 1]]

function fmt2(v) { return String(Math.round(v * 100) / 100) }

// Corner from S, turning at corner point C, ending at E (C - S and E - C perpendicular; lengths may differ).
function via(sx, sy, cx, cy, ex, ey, fmt) {
    const f = fmt || fmt2
    const ax = cx - sx, ay = cy - sy, bx = ex - cx, by = ey - cy
    if (Math.hypot(ax, ay) <= 0.5 || Math.hypot(bx, by) <= 0.5) return " L" + f(ex) + " " + f(ey)
    const pt = i => f(sx + UNIT[i][0] * ax + UNIT[i][1] * bx) + " " + f(sy + UNIT[i][0] * ay + UNIT[i][1] * by)
    return " C" + pt(0) + " " + pt(1) + " " + pt(2) + " C" + pt(3) + " " + pt(4) + " " + pt(5)
}

// Same corner as the SVG quarter arc "A r r 0 0 sweep ex ey" drawn from (sx, sy).
function arc(sx, sy, ex, ey, sweep, fmt) {
    const same = Math.sign(ex - sx) === Math.sign(ey - sy)
    const atEnd = sweep ? same : !same   // corner point (ex, sy), else (sx, ey)
    return atEnd ? via(sx, sy, ex, sy, ex, ey, fmt) : via(sx, sy, sx, ey, ex, ey, fmt)
}

// Corner rounding corner point C and ending at E, with the start implied by the arc's sweep (HerdrGeom's form).
function at(cx, cy, ex, ey, sweep, fmt) {
    const bx = ex - cx, by = ey - cy
    const ax = sweep ? by : -by, ay = sweep ? -bx : bx
    return via(cx - ax, cy - ay, cx, cy, ex, ey, fmt)
}
