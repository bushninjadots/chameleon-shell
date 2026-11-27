// polarMath.mjs — CHAM-20 Mechanical Orbital Dial geometry:
//   • 4 diagonal quadrants (TL 225° GIT, TR 315° QUICK, BL 135° MEDIA, BR 45° WALL)
//   • Dynamic 150° active quadrant expansion + physical radial dislocation vectors
//   • Non-overlapping 45° elbow blueprint callouts anchored outside the dislocated wheel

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

// 4 mechanical diagonal quadrants (screen coords: 0°=East, 90°=South, 180°=West, 270°=North):
//   0 = Top-Left     (225° — GIT // REPOS)
//   1 = Top-Right    (315° — QUICK // SYS)
//   2 = Bottom-Left  (135° — MEDIA // MPRIS)
//   3 = Bottom-Right ( 45° — WALL // THEME)
const CW_ORDER = [3, 2, 0, 1]; // BR (45°), BL (135°), TL (225°), TR (315°)
const BASE_MID = [225 * DEG, 315 * DEG, 135 * DEG, 45 * DEG];

export function quadrantMidDeg(q) {
    return Math.round(BASE_MID[clamp(Math.round(q || 0), 0, 3)] / DEG);
}

export function quadrantVector(q) {
    const rad = BASE_MID[clamp(Math.round(q || 0), 0, 3)];
    return { x: Math.cos(rad), y: Math.sin(rad), rad: rad };
}

export function quadrantSpan(q) {
    const mid = BASE_MID[clamp(Math.round(q || 0), 0, 3)];
    return { start: mid - 45 * DEG, end: mid + 45 * DEG, mid: mid };
}

// Dynamic 150° active quadrant expansion vs 3 compact 70° inactive sectors
export function dynamicQuadrantSpans(activeQ) {
    const qAct = clamp(Math.round(activeQ || 0), 0, 3);
    const activeArc = 150 * DEG;
    const inactiveArc = (TAU - activeArc) / 3; // 70° each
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
    if (deg >= 180 && deg < 270) return 0; // TL
    if (deg >= 270) return 1;              // TR
    if (deg >= 90 && deg < 180) return 2;  // BL
    return 3;                              // BR
}

// Build evenly separated radial wedges around a (potentially physically dislocated) deck center (dx, dy)
// + 45° elbow blueprint callouts guaranteed never to overlap the wheel or each other.
export function buildWedges(cx, cy, rInner, rOuter, startRad, endRad, count, gapPx, shelfW, canvasH, canvasW, shiftX, shiftY, clearR) {
    const out = [];
    const n = Math.max(0, count);
    if (n === 0 || rOuter <= rInner) return out;

    const sx = shiftX || 0;
    const sy = shiftY || 0;
    const dcx = cx + sx;
    const dcy = cy + sy;
    const totalSpan = endRad - startRad;
    const gapRad = Math.min(totalSpan * 0.06, (gapPx || 6) / Math.max(40, rOuter));
    const step = (totalSpan - gapRad * (n + 1)) / n;
    const sw = shelfW || 184;
    const minRowGap = 40;
    const ch = canvasH || 760;
    const cw = canvasW || 1280;
    const rMid = (rInner + rOuter) * 0.5;
    const safeClear = clearR || (rOuter + 56);

    for (let i = 0; i < n; i++) {
        const a0 = startRad + gapRad + i * (step + gapRad);
        const a1 = a0 + Math.max(0.04, step);
        const mid = (a0 + a1) * 0.5;
        const pMid = polarToXY(dcx, dcy, rMid, mid);
        const p0 = polarToXY(dcx, dcy, rOuter + 4, mid);
        const p1 = polarToXY(dcx, dcy, rOuter + 28, mid);
        // Split callouts cleanly onto the left or right flank of the active quadrant
        const c = Math.cos(mid);
        const side = Math.abs(c) < 0.08 ? (sx < -1 ? -1 : sx > 1 ? 1 : (i < n / 2 ? -1 : 1)) : (c >= 0 ? 1 : -1);
        out.push({
            index: i,
            start: a0,
            end: a1,
            mid: mid,
            dcx: dcx,
            dcy: dcy,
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

    // Separate vertical label rows independently on left & right flanks so callouts never collide
    for (const side of [-1, 1]) {
        const group = [];
        for (let i = 0; i < out.length; i++) if (out[i].side === side) group.push(out[i]);
        if (group.length === 0) continue;
        group.sort((a, b) => a.p2y - b.p2y);
        const topLim = 44;
        const botLim = ch - 44;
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
            const chordX = Math.sqrt(Math.max(0, safeClear * safeClear - dyC * dyC));
            const minOutX = cx + side * Math.max(chordX + 14, Math.abs(g.p0x - cx) + 18);
            // 45-degree elbow projection
            const dyElbow = Math.abs(g.p2y - g.p0y);
            const projX = g.p0x + side * Math.max(18, Math.min(48, dyElbow * 0.7));
            g.p1x = side > 0 ? Math.max(minOutX, projX) : Math.min(minOutX, projX);
            g.p1y = g.p2y;
            g.p2x = g.p1x + side * 16;
            const rawLX = side > 0 ? g.p2x + 6 : g.p2x - 6 - sw;
            g.labelX = clamp(rawLX, 12, cw - sw - 12);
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

export function arcSliderValue(angleRad, startRad, endRad) {
    const span = endRad - startRad;
    if (span <= 0.01) return -1;
    let d = normAngle(angleRad - startRad);
    if (d > TAU - 0.16) d = 0;
    if (d > span + 0.16) return -1;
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

// Smoothly resample 32 cava spectrum bins into N (e.g. 120) full-360° perimeter bars
export function resampleSpectrum360(rawBins, count) {
    const n = Math.max(16, count || 120);
    const out = new Array(n);
    const src = Array.isArray(rawBins) && rawBins.length > 0 ? rawBins : null;
    if (!src) {
        for (let i = 0; i < n; i++) out[i] = 0;
        return out;
    }
    const m = src.length;
    // Mirror low→high around the circle so bass clusters cleanly at the bottom quadrants and highs at the top
    for (let i = 0; i < n; i++) {
        const half = n * 0.5;
        const distFromBot = Math.abs(((i + n * 0.75) % n) - half) / half; // 0 at bottom (90°), 1 at top (270°)
        const f = clamp(distFromBot, 0, 1) * (m - 1);
        const i0 = Math.floor(f);
        const i1 = Math.min(m - 1, i0 + 1);
        const frac = f - i0;
        const v = (Number(src[i0]) || 0) * (1 - frac) + (Number(src[i1]) || 0) * frac;
        out[i] = clamp(v, 0, 1);
    }
    return out;
}
