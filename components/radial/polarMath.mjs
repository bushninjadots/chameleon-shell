// polarMath.mjs — pure polar geometry helpers for RadialHub (no flat/flatMap, no object rest).

export const TAU = Math.PI * 2;
export const DEG = Math.PI / 180;

export function clamp(v, lo, hi) {
    return Math.min(hi, Math.max(lo, v));
}

export function normAngle(a) {
    let r = a % TAU;
    if (r < 0) r += TAU;
    return r;
}

export function angleDiff(a, b) {
    let d = (b - a + Math.PI) % TAU - Math.PI;
    if (d < -Math.PI) d += TAU;
    return d;
}

export function polarToXY(cx, cy, r, rad) {
    return { x: cx + Math.cos(rad) * r, y: cy + Math.sin(rad) * r };
}

export function xyToPolar(cx, cy, x, y) {
    const dx = x - cx;
    const dy = y - cy;
    return { r: Math.hypot(dx, dy), angle: normAngle(Math.atan2(dy, dx)) };
}

// 4 equal 90° quadrants mapped cleanly to the 4 interchangeable RadialHub slots:
//   0 = leftFan          (West:  135°..225°)
//   1 = rightActions     (East:  315°..45°)
//   2 = bottomArcs       (South:  45°..135°)
//   3 = bottomRightGraph (North: 225°..315°)
export function quadrantAtAngle(rad) {
    const deg = (normAngle(rad) / DEG);
    if (deg >= 135 && deg < 225) return 0;
    if (deg >= 45 && deg < 135) return 2;
    if (deg >= 225 && deg < 315) return 3;
    return 1;
}

export function quadrantSpan(q) {
    if (q === 0) return { start: 135 * DEG, end: 225 * DEG, mid: 180 * DEG };
    if (q === 1) return { start: -45 * DEG, end: 45 * DEG, mid: 0 };
    if (q === 2) return { start: 45 * DEG, end: 135 * DEG, mid: 90 * DEG };
    return { start: 225 * DEG, end: 315 * DEG, mid: 270 * DEG };
}

// Evenly spaced spoke positions along an angular span
export function spokePositions(cx, cy, rInner, rOuter, startRad, endRad, count) {
    const out = [];
    const n = Math.max(0, count);
    if (n === 0) return out;
    for (let i = 0; i < n; i++) {
        const u = n === 1 ? 0.5 : i / (n - 1);
        const rad = startRad + (endRad - startRad) * u;
        const p0 = polarToXY(cx, cy, rInner, rad);
        const p1 = polarToXY(cx, cy, rOuter, rad);
        out.push({ index: i, angle: rad, x0: p0.x, y0: p0.y, x: p1.x, y: p1.y });
    }
    return out;
}

// Polar sparkline vertices for an array of numeric samples over an arc
export function sparklinePoints(cx, cy, rBase, rAmp, startRad, endRad, values) {
    const out = [];
    const arr = Array.isArray(values) ? values : [];
    const n = arr.length;
    if (n === 0) return out;
    let peak = 1;
    for (let i = 0; i < n; i++) peak = Math.max(peak, Number(arr[i]) || 0);
    for (let i = 0; i < n; i++) {
        const u = n === 1 ? 0.5 : i / (n - 1);
        const rad = startRad + (endRad - startRad) * u;
        const norm = clamp((Number(arr[i]) || 0) / peak, 0, 1);
        const pt = polarToXY(cx, cy, rBase + norm * rAmp, rad);
        out.push({ x: pt.x, y: pt.y, value: norm, angle: rad });
    }
    return out;
}

export function hitNode(mx, my, nodes, hitR) {
    const r2 = hitR * hitR;
    let best = -1, bestD = r2;
    for (let i = 0; i < nodes.length; i++) {
        const dx = mx - nodes[i].x;
        const dy = my - nodes[i].y;
        const d = dx * dx + dy * dy;
        if (d <= bestD) { bestD = d; best = i; }
    }
    return best;
}
