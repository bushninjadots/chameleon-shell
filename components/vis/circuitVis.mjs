// Ported from evil-disco/lib/circuitVis.mjs (same author, 2026-11-27) — keep the two in sync; only strands() differs: same points, less work.
// Bar visualisers (bar.visualizer), after the reference sheets: strands (many thin sine
// strands tapering at both ends), led (segment columns with peak caps), spikes (mirrored
// bars), dots (dotted bars), scope (one line). Pure: levels in, shapes out, so a Canvas
// paints them and node tests them. QML JS limits: no flat/flatMap, no rest destructuring.

export const VIS_STYLES = ["waves", "bars", "mirror", "strands", "led", "spikes", "dots", "scope"];
// where the visualiser takes its colours: the wallpaper's, the accent, or the text colour
export const VIS_COLOURS = ["wallpaper", "accent", "mono"];

// The style after `style` in the reference sheet order (right-clicking the sound module
// walks this list). An unknown or missing style starts at the first one.
export function nextVisualizer(style) {
    const i = VIS_STYLES.indexOf(style);
    return VIS_STYLES[i < 0 ? 0 : (i + 1) % VIS_STYLES.length];
}
// how big the module draws it: [width, height] px
export const VIS_SIZES = { small: [72, 16], medium: [112, 22], large: [168, 28] };

const clamp01 = v => Number.isFinite(v) ? Math.max(0, Math.min(1, v)) : 0;

// The level for column i of n, sampled from the bands (0 when there is nothing).
export function sample(levels, i, n) {
    const l = levels && typeof levels.length === "number" ? levels : [];
    if (l.length === 0 || n <= 0) return 0;
    return clamp01(l[Math.min(l.length - 1, Math.floor((i + 0.5) * l.length / n))]);
}

// strands: `count` sine strands across the width, each swinging with the level under it,
// all tapering to the middle line at both ends. → [[x, y] points] per strand
// It is drawn 30 times a second, so what does not change between two pictures (the taper and the sines along the width)
// is kept: sin(phase + x) = sin(phase) cos(x) + cos(phase) sin(x), and the level under a point is read once for all strands.
let table = null;
function strandTable(steps) {
    if (table && table.steps === steps) return table;
    const env = [], sin = [[], [], []], cos = [[], [], []];
    for (let k = 0; k <= steps; k++) {
        const u = k / steps;
        env.push(Math.sin(Math.PI * u));                  // tapers at both ends
        for (let f = 0; f < 3; f++) {
            const x = u * Math.PI * 2 * (2 + f * 0.6);
            sin[f].push(Math.sin(x));
            cos[f].push(Math.cos(x));
        }
    }
    return table = { steps, env, sin, cos };
}
// → { xs, ys: [heights] per strand }: the points without an object for each, for the painter
export function strandLines(levels, w, h, count, t) {
    const n = Math.max(2, Math.round(count || 8));
    const steps = Math.max(12, Math.round(w / 3));
    const tab = strandTable(steps), mid = h / 2;
    const xs = [], amp = [], ys = [];
    for (let k = 0; k <= steps; k++) {
        xs.push(k / steps * w);
        amp.push((0.4 + 0.6 * sample(levels, k, steps + 1)) * (mid - 1) * tab.env[k]);
    }
    for (let s = 0; s < n; s++) {
        const phase = s * 1.9 + (t || 0) * (1.2 + s * 0.17);
        const less = 1 - s / (n * 1.4), a = Math.sin(phase) * less, b = Math.cos(phase) * less;
        const sin = tab.sin[s % 3], cos = tab.cos[s % 3], y = [];
        for (let k = 0; k <= steps; k++) y.push(mid + amp[k] * (a * cos[k] + b * sin[k]));
        ys.push(y);
    }
    return { xs, ys };
}
export function strands(levels, w, h, count, t) {
    const l = strandLines(levels, w, h, count, t);
    return l.ys.map(y => y.map((v, k) => [l.xs[k], v]));
}

// led: `cols` columns of `segs` segments; lit up to the level, the peak cap where `peaks`
// holds it. → [{ x, y, w, h, kind: "lit" | "cap" | "off", s (segment index), of }]
export function led(levels, w, h, cols, segs, peaks) {
    const c = Math.max(1, Math.round(cols || 16)), n = Math.max(2, Math.round(segs || 6));
    const gap = 2, sg = 1;
    const cw = (w - (c - 1) * gap) / c, sh = (h - (n - 1) * sg) / n;
    const out = [];
    for (let i = 0; i < c; i++) {
        const lit = Math.round(sample(levels, i, c) * n);
        const pk = Math.round(clamp01(peaks && peaks[i]) * n);
        for (let s = 0; s < n; s++) {
            const kind = s < lit ? "lit" : (s === pk - 1 && pk > lit ? "cap" : "off");
            out.push({ x: i * (cw + gap), y: h - (s + 1) * sh - s * sg, w: cw, h: sh, kind, s, of: n });
        }
    }
    return out;
}

// The peaks after one tick: up to a new level at once, down slowly. → [0..1]
export function fallPeaks(levels, peaks, cols, fall) {
    const c = Math.max(1, Math.round(cols || 16));
    const f = Number.isFinite(fall) ? fall : 0.03;
    const out = [];
    for (let i = 0; i < c; i++) {
        const v = sample(levels, i, c), p = peaks && Number.isFinite(peaks[i]) ? peaks[i] : 0;
        out.push(v >= p ? v : Math.max(0, p - f));
    }
    return out;
}

// spikes: `n` thin bars mirrored round the middle line. → [{ x, y, w, h }]
export function spikes(levels, w, h, n) {
    const c = Math.max(1, Math.round(n || 24));
    const pitch = w / c, bw = Math.max(1, pitch * 0.45);
    const out = [];
    for (let i = 0; i < c; i++) {
        const v = Math.max(0.06, sample(levels, i, c));
        const bh = v * (h - 2);
        out.push({ x: i * pitch + (pitch - bw) / 2, y: (h - bh) / 2, w: bw, h: bh });
    }
    return out;
}

// dots: `cols` columns of dots, lit up from the bottom. → [{ x, y, r, lit }]
export function dots(levels, w, h, cols, rows) {
    const c = Math.max(1, Math.round(cols || 16)), n = Math.max(2, Math.round(rows || 5));
    const px = w / c, py = h / n, r = Math.max(0.8, Math.min(px, py) * 0.32);
    const out = [];
    for (let i = 0; i < c; i++) {
        const lit = Math.round(sample(levels, i, c) * n);
        for (let k = 0; k < n; k++)
            out.push({ x: i * px + px / 2, y: h - k * py - py / 2, r, lit: k < lit });
    }
    return out;
}

// scope: one line through the bands, alternating above and below the middle. → [[x, y]]
export function scope(levels, w, h) {
    const steps = Math.max(8, Math.round(w / 4));
    const pts = [];
    for (let k = 0; k <= steps; k++) {
        const v = sample(levels, k, steps + 1);
        pts.push([k / steps * w, h / 2 + (k % 2 === 0 ? -1 : 1) * v * (h / 2 - 1) * Math.sin(Math.PI * k / steps)]);
    }
    return pts;
}

// bars: a plain spectrum, `n` bars standing on the floor with a gap between, never quite
// empty while it plays. → [{ x, y, w, h }]
export function bars(levels, w, h, n, gap) {
    const c = Math.max(1, Math.round(n || 16));
    const g = Number.isFinite(gap) ? Math.max(0, gap) : 2;
    const bw = Math.max(1, (w - g * (c - 1)) / c);
    const out = [];
    for (let i = 0; i < c; i++) {
        const bh = Math.max(2, sample(levels, i, c) * h);
        out.push({ x: i * (bw + g), y: h - bh, w: bw, h: bh });
    }
    return out;
}

// mirror: the same bars, centred on the middle line and growing both ways. → [{ x, y, w, h }]
export function mirror(levels, w, h, n, gap) {
    return bars(levels, w, h, n, gap).map(b => ({ x: b.x, y: (h - b.h) / 2, w: b.w, h: b.h }));
}

// The level at f (0..1 along), blended linearly between neighbouring bands.
export function smooth(levels, f) {
    const l = levels && typeof levels.length === "number" ? levels : [];
    if (l.length === 0) return 0;
    const x = clamp01(f) * (l.length - 1);
    const i = Math.floor(x), j = Math.min(l.length - 1, i + 1);
    return clamp01(l[i] + (l[j] - l[i]) * (x - i));
}

// The bar's own line as the waveform (bar.musicLine): points along a baseline polyline, each
// pushed off it by the level at that point. side: 0 = both ways (a wave round the line),
// 1 = outward only (a plate's edge lifting away from it). The ends taper to the line, so it
// stays joined to what it runs into. o = { line: [[x, y]], levels, amp, side, step, t }
// → [[x, y]]
export function musicLine(o) {
    const line = Array.isArray(o.line) ? o.line : [];
    if (line.length < 2) return [];
    const amp = Number.isFinite(o.amp) ? o.amp : 6;
    const step = Number.isFinite(o.step) && o.step > 1 ? o.step : 6;
    const t = Number.isFinite(o.t) ? o.t : 0;
    // walk the line at even steps
    const pts = [];
    let total = 0;
    const lens = [0];
    for (let i = 1; i < line.length; i++) {
        total += Math.hypot(line[i][0] - line[i - 1][0], line[i][1] - line[i - 1][1]);
        lens.push(total);
    }
    if (total <= 0) return [];
    const n = Math.max(2, Math.round(total / step));
    let seg = 1;
    for (let k = 0; k <= n; k++) {
        const d = total * k / n;
        while (seg < line.length - 1 && lens[seg] < d) seg++;
        const a = line[seg - 1], b = line[seg];
        const L = lens[seg] - lens[seg - 1];
        const f = L > 0 ? (d - lens[seg - 1]) / L : 0;
        const x = a[0] + (b[0] - a[0]) * f, y = a[1] + (b[1] - a[1]) * f;
        // the normal, pointing down the screen for a left-to-right line
        const nx = L > 0 ? -(b[1] - a[1]) / L : 0, ny = L > 0 ? (b[0] - a[0]) / L : 1;
        const taper = Math.sin(Math.PI * k / n);
        // the level here, blended between the bands so it rises and falls smoothly along the
        // bar, with a ripple travelling through it so it reads as a wave, not a step
        const v = smooth(o.levels, d / total);
        const ripple = Math.sin(d * 0.09 - t * 7);
        const swing = o.side === 1 ? v * (0.5 + 0.5 * Math.abs(ripple)) : v * ripple;
        pts.push([x + nx * swing * amp * taper, y + ny * swing * amp * taper]);
    }
    return pts;
}
