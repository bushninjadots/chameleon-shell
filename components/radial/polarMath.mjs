// polarMath.mjs — pure polar geometry + 170° dynamic quadrant expansion + non-overlapping blueprint callouts.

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

// Cardinal centers of the 4 spatial quadrants in clockwise screen coordinates:
//   0 = West  (180° — GIT // REPOS)
//   3 = North (270° — WALL // THEME)
//   1 = East  (0°   — QUICK // SYS)
//   2 = South (90°  — MEDIA // MPRIS)
const CW_ORDER = [1, 2, 0, 3]; // East (0°), South (90°), West (180°), North (270°)
const BASE_MID = [180 * DEG, 0, 90 * DEG, 270 * DEG];

export function quadrantSpan(q) {
    if (q === 0) return { start: 135 * DEG, end: 225 * DEG, mid: 180 * DEG };
    if (q === 1) return { start: -45 * DEG, end: 45 * DEG, mid: 0 };
    if (q === 2) return { start: 45 * DEG, end: 135 * DEG, mid: 90 * DEG };
    return { start: 225 * DEG, end: 315 * DEG, mid: 270 * DEG };
}

// Dynamic 170° active quadrant expansion: activeQ gets 170°, the 3 inactive quadrants tile the remaining 190° (~63.3° each).
export function dynamicQuadrantSpans(activeQ) {
    const qAct = clamp(Math.round(activeQ || 0), 0, 3);
    const activeArc = 170 * DEG;
    const inactiveArc = (TAU - activeArc) / 3;
    const midAct = BASE_MID[qAct];
    const startAct = midAct - activeArc * 0.5;
    const endAct = midAct + activeArc * 0.5;

    const spans = new Array(4);
    spans[qAct] = { q: qAct, start: startAct, end: endAct, mid: midAct, active: true };

    const idx = CW_ORDER.indexOf(qAct);
    let cursor = endAct;
    for (let step = 1; step <= 3; step++) {
        const q = CW_ORDER[(idx + step) % 4];
        const s = cursor;
        const e = cursor + inactiveArc;
        spans[q] = { q: q, start: s, end: e, mid: (s + e) * 0.5, active: false };
        cursor = e;
    }
    return spans;
}

export function dynamicQuadrantAtAngle(rad, activeQ) {
    const spans = dynamicQuadrantSpans(activeQ);
    let best = activeQ, bestD = 99;
    for (let q = 0; q < 4; q++) {
        const sp = spans[q];
        const half = (sp.end - sp.start) * 0.5;
        const d = Math.abs(angleDiff(rad, sp.mid));
        if (d <= half + 0.005 && d < bestD) { bestD = d; best = q; }
    }
    return best;
}

export function quadrantAtAngle(rad) {
    const deg = normAngle(rad) / DEG;
    if (deg >= 135 && deg < 225) return 0;
    if (deg >= 45 && deg < 135) return 2;
    if (deg >= 225 && deg < 315) return 3;
    return 1;
}

// Build evenly separated radial wedges with `gapPx` angular spacing + non-overlapping horizontal callout anchors.
export function buildWedges(cx, cy, rInner, rOuter, startRad, endRad, count, gapPx, shelfW, canvasH, canvasW) {
    const out = [];
    const n = Math.max(0, count);
    if (n === 0 || rOuter <= rInner) return out;

    const totalSpan = endRad - startRad;
    const gapRad = Math.min(totalSpan * 0.06, (gapPx || 6) / Math.max(40, rOuter));
    const step = (totalSpan - gapRad * (n + 1)) / n;
    const sw = shelfW || 168;
    const minRowGap = 38;
    const ch = canvasH || 640;
    const cw = canvasW || 980;
    const rMid = (rInner + rOuter) * 0.5;

    for (let i = 0; i < n; i++) {
        const a0 = startRad + gapRad + i * (step + gapRad);
        const a1 = a0 + Math.max(0.04, step);
        const mid = (a0 + a1) * 0.5;
        const pMid = polarToXY(cx, cy, rMid, mid);
        const p0 = polarToXY(cx, cy, rOuter + 3, mid);
        const p1 = polarToXY(cx, cy, rOuter + 24, mid);
        // Split top/bottom wedges cleanly left vs right by cos(mid) so callouts fan symmetrically
        const c = Math.cos(mid);
        const side = Math.abs(c) < 0.02 ? (i < n / 2 ? -1 : 1) : (c >= 0 ? 1 : -1);
        out.push({
            index: i,
            start: a0,
            end: a1,
            mid: mid,
            midX: pMid.x,
            midY: pMid.y,
            p0x: p0.x, p0y: p0.y,
            p1x: p1.x, p1y: p1.y,
            p2x: p1.x + side * 18,
            p2y: p1.y,
            side: side,
            labelX: side > 0 ? p1.x + 22 : p1.x - 22 - sw,
            labelW: sw
        });
    }

    // Separate vertical label rows independently on left & right sides so horizontal callouts NEVER collide
    for (const side of [-1, 1]) {
        const group = [];
        for (let i = 0; i < out.length; i++) if (out[i].side === side) group.push(out[i]);
        if (group.length === 0) continue;
        group.sort((a, b) => a.p2y - b.p2y);
        const topLim = 34;
        const botLim = ch - 34;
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
        if (group[0].p2y < topLim) {
            group[0].p2y = topLim;
            for (let i = 1; i < group.length; i++) {
                if (group[i].p2y - group[i - 1].p2y < minRowGap) {
                    group[i].p2y = Math.min(botLim, group[i - 1].p2y + minRowGap);
                }
            }
        }
        for (let i = 0; i < group.length; i++) {
            const g = group[i];
            const dyC = g.p2y - cy;
            const rim = rOuter + 24;
            const chordX = Math.sqrt(Math.max(0, rim * rim - dyC * dyC));
            const minOutX = cx + side * Math.max(chordX + 14, Math.abs(g.p0x - cx) + 16);
            g.p1x = side > 0 ? Math.max(minOutX, g.p0x + 14) : Math.min(minOutX, g.p0x - 14);
            g.p1y = g.p2y;
            g.p2x = g.p1x + side * 14;
            const rawLX = side > 0 ? g.p2x + 5 : g.p2x - 5 - sw;
            g.labelX = clamp(rawLX, 10, cw - sw - 10);
        }
    }

    return out;
}

export function wedgeAtAngle(angleRad, wedges) {
    if (!wedges || wedges.length === 0) return -1;
    let best = -1, bestD = 99;
    for (let i = 0; i < wedges.length; i++) {
        const w = wedges[i];
        const half = Math.abs(w.end - w.start) * 0.54;
        const d = Math.abs(angleDiff(angleRad, w.mid));
        if (d <= half && d < bestD) { bestD = d; best = i; }
    }
    return best;
}

// Compute normalized 0..1 value along a curved arc slider (startRad..endRad) from polar angle
export function arcSliderValue(angleRad, startRad, endRad) {
    const span = endRad - startRad;
    if (span <= 0.01) return -1;
    let d = normAngle(angleRad - startRad);
    if (d > TAU - 0.15) d = 0;
    if (d > span + 0.15) return -1;
    return clamp(d / span, 0, 1);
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
