// polarMath.mjs — pure polar geometry + 45° blueprint leader layout for RadialHub.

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

// 4 spatial quadrants:
//   0 = leftFan          (West:  135°..225°)
//   1 = rightActions     (East:  315°..45°)
//   2 = bottomArcs       (South:  45°..135°)
//   3 = bottomRightGraph (North: 225°..315°)
export function quadrantAtAngle(rad) {
    const deg = normAngle(rad) / DEG;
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

// Build evenly separated radial wedges with `gapPx` angular spacing + 45° elbow blueprint callouts.
// Resolves vertical overlap on each side so horizontal labels stay razor-sharp and never collide.
export function buildWedges(cx, cy, rInner, rOuter, startRad, endRad, count, gapPx, shelfW, canvasH) {
    const out = [];
    const n = Math.max(0, count);
    if (n === 0 || rOuter <= rInner) return out;

    const totalSpan = endRad - startRad;
    const gapRad = Math.min(totalSpan * 0.08, (gapPx || 6) / Math.max(40, rOuter));
    const step = (totalSpan - gapRad * (n + 1)) / n;
    const sw = shelfW || 132;
    const minRowGap = 30;

    for (let i = 0; i < n; i++) {
        const a0 = startRad + gapRad + i * (step + gapRad);
        const a1 = a0 + Math.max(0.03, step);
        const mid = (a0 + a1) * 0.5;
        const p0 = polarToXY(cx, cy, rOuter + 3, mid);
        const p1 = polarToXY(cx, cy, rOuter + 22, mid);
        const side = Math.cos(mid) >= -0.001 ? 1 : -1;
        out.push({
            index: i,
            start: a0,
            end: a1,
            mid: mid,
            p0x: p0.x, p0y: p0.y,
            p1x: p1.x, p1y: p1.y,
            p2x: p1.x + side * 18,
            p2y: p1.y,
            side: side,
            labelX: side > 0 ? p1.x + 22 : p1.x - 22 - sw,
            labelW: sw
        });
    }

    // Separate vertical label rows independently on left & right sides so horizontal callouts never collide
    for (const side of [-1, 1]) {
        const group = [];
        for (let i = 0; i < out.length; i++) if (out[i].side === side) group.push(out[i]);
        if (group.length <= 1) continue;
        group.sort((a, b) => a.p2y - b.p2y);
        const topLim = 24;
        const botLim = (canvasH || 580) - 28;
        for (let i = 1; i < group.length; i++) {
            if (group[i].p2y - group[i - 1].p2y < minRowGap) {
                group[i].p2y = group[i - 1].p2y + minRowGap;
            }
        }
        if (group[group.length - 1].p2y > botLim) {
            group[group.length - 1].p2y = botLim;
            for (let i = group.length - 2; i >= 0; i--) {
                if (group[i + 1].p2y - group[i].p2y < minRowGap) {
                    group[i].p2y = Math.max(topLim, group[i + 1].p2y - minRowGap);
                }
            }
        }
        for (let i = 0; i < group.length; i++) {
            const g = group[i];
            // Push elbow cleanly outside the radial circle at that y-level so callouts never overlap wedges
            const dyC = g.p2y - cy;
            const chordX = Math.sqrt(Math.max(0, (rOuter + 14) * (rOuter + 14) - dyC * dyC));
            const minOutX = cx + side * Math.max(chordX + 12, Math.abs(g.p0x - cx) + 14);
            g.p1x = side > 0 ? Math.max(minOutX, g.p0x + 16) : Math.min(minOutX, g.p0x - 16);
            g.p1y = g.p2y;
            g.p2x = g.p1x + side * 14;
            g.labelX = side > 0 ? g.p2x + 4 : g.p2x - 4 - sw;
        }
    }

    return out;
}

export function wedgeAtAngle(angleRad, wedges) {
    if (!wedges || wedges.length === 0) return -1;
    let best = -1, bestD = 99;
    for (let i = 0; i < wedges.length; i++) {
        const w = wedges[i];
        const half = Math.abs(w.end - w.start) * 0.55;
        const d = Math.abs(angleDiff(angleRad, w.mid));
        if (d <= half && d < bestD) { bestD = d; best = i; }
    }
    return best;
}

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
