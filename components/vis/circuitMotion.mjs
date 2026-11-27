// Ported unchanged from evil-disco/lib/circuitMotion.mjs (same author, 2026-11-27) — keep the two in sync.
// Mechanical motion from the ED_* library (docs/superpowers/specs/2026-11-17-living-circuit.md,
// "motion language"): a shutter whose slats roll off an island's content as it opens and back
// over it as it closes (ED_Shutter), and the hazard band urgent notifications wear
// (ED_Strip_Hatch), whose stripes a light runs across. The sizes come from the drawn assets;
// these work out where each piece is at a given moment. Pure; shared with QML, so no
// flat/flatMap and no object rest.

const isObj = v => v !== null && typeof v === "object" && !Array.isArray(v);
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const easeInOut = t => t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;

// the parts named `prefix`1, `prefix`2, … in order → their top edges (px, ascending)
function partTops(asset, prefix) {
    const tops = [];
    if (!isObj(asset) || !Array.isArray(asset.parts)) return tops;
    asset.parts.forEach((name, i) => {
        if (typeof name === "string" && name.indexOf(prefix) === 0) {
            let top = Infinity;
            for (const q of asset.paths[i]) top = Math.min(top, q[1]);
            tops.push(top);
        }
    });
    return tops.sort((a, b) => a - b);
}

// ED_Shutter → the distance from one slat to the next, px (26 if the asset says nothing).
export function slatPitch(asset) {
    const t = partTops(asset, "slat_");
    return t.length >= 2 && t[1] - t[0] > 2 ? t[1] - t[0] : 26;
}

// How many slats a shutter of `pitch` px needs to cover `h` px.
export function slatCount(h, pitch) {
    const p = Number.isFinite(pitch) && pitch >= 4 ? pitch : 26;
    return Number.isFinite(h) && h > 0 ? Math.ceil(h / p) : 0;
}

// Slat `i` of the shutter over `room` ({ x, y, w, h }) at `open` 0 (shut) → 1 (open): slats of
// `pitch` px, top first, each rolling up into its own top edge over part of the run, the next
// a beat behind. → { x, y, w, h, cover } (cover 0..1; h 0 once it is up).
export function slatAt(room, open, pitch, i) {
    const r = isObj(room) ? room : { x: 0, y: 0, w: 0, h: 0 };
    const p = Number.isFinite(pitch) && pitch >= 4 ? pitch : 26;
    const t = Number.isFinite(open) ? clamp(open, 0, 1) : 0;
    const n = Math.max(1, slatCount(r.h, p));
    // each slat moves over `d` of the run; the starts spread over the rest
    const d = n > 1 ? 0.45 : 1;
    const step = n > 1 ? (1 - d) / (n - 1) : 0;
    const cover = 1 - easeInOut(clamp((t - i * step) / d, 0, 1));
    const top = r.y + i * p;
    const full = clamp(r.y + r.h - top, 0, p);
    return { x: r.x, y: top, w: r.w, h: full * cover, cover };
}

// Every slat still (partly) down → [{ x, y, w, h, cover }].
export function shutterSlats(room, open, pitch) {
    const n = slatCount(isObj(room) ? room.h : 0, pitch);
    const out = [];
    for (let i = 0; i < n; i++) {
        const q = slatAt(room, open, pitch, i);
        if (q.cover > 0 && q.h > 0) out.push(q);
    }
    return out;
}

// ED_Strip_Hatch → the distance between stripes along the strip, px (16 if the asset says nothing).
export function hatchPitch(asset) {
    if (!isObj(asset) || !Array.isArray(asset.parts)) return 16;
    const xs = [];
    asset.parts.forEach((name, i) => {
        if (typeof name === "string" && name.indexOf("stripe_") === 0) {
            const p = asset.paths[i];
            // where the stripe meets the strip's bottom edge (its largest y)
            let best = p[0];
            for (const q of p) if (q[1] > best[1]) best = q;
            xs.push(best[0] - (asset.h - best[1]));
        }
    });
    xs.sort((a, b) => a - b);
    return xs.length >= 2 && xs[1] - xs[0] > 2 ? xs[1] - xs[0] : 16;
}

// 45° stripes across a band `w` × `h`, every `pitch` px, clipped to it → [[x0, y0], [x1, y1]]
// running bottom-left to top-right.
export function hatchStripes(w, h, pitch) {
    const p = Number.isFinite(pitch) && pitch >= 3 ? pitch : 16;
    const out = [];
    if (!(w > 0 && h > 0)) return out;
    for (let x = -h; x < w; x += p) {
        // the full stripe runs from (x, h) to (x + h, 0); clip it to 0..w
        let ax = x, ay = h, bx = x + h, by = 0;
        if (ax < 0) { ay = h + ax; ax = 0; }
        if (bx > w) { by = bx - w; bx = w; }
        if (bx - ax > 0.5) out.push([[ax, ay], [bx, by]]);
    }
    return out;
}

// A light running across `n` parts: at `phase` 0 → 1 its peak moves from before the first to
// past the last; each part's brightness 0..1 falls off over `width` (a share of the run).
export function chaseLevels(n, phase, width) {
    const k = Number.isInteger(n) && n > 0 ? n : 0;
    const wd = Number.isFinite(width) && width > 0 ? width : 0.3;
    const ph = Number.isFinite(phase) ? phase : 0;
    const peak = -wd + ph * (1 + 2 * wd);
    const out = [];
    for (let i = 0; i < k; i++) {
        const x = k > 1 ? i / (k - 1) : 0.5;
        out.push(Math.max(0, 1 - Math.abs(x - peak) / wd));
    }
    return out;
}

// ── layered waves (the visualiser, after the reference wave sheets) ──────────────────────

// `layers` thin wave lines across w × h from audio levels (0..1 each band): each a smooth curve
// whose height at a band follows that band's level, phase-shifted per layer and per moment `t`
// (s), the outer layers lower, so they braid like a sound wave. Flat (on the middle line) when
// quiet. → [[[x, y], …], …], `samples` points per line.
export function waveLayers(levels, w, h, layers, t, samples) {
    const lv = levels && levels.length ? levels : [];
    const n = Number.isInteger(layers) && layers > 0 ? layers : 4;
    const k = Number.isInteger(samples) && samples > 1 ? samples : 48;
    const mid = h / 2, out = [];
    const level = x => {
        if (lv.length === 0) return 0;
        const f = x * (lv.length - 1), i = Math.floor(f), j = Math.min(lv.length - 1, i + 1), u = f - i;
        const a = Number(lv[i]) || 0, b = Number(lv[j]) || 0;
        return clamp(a + (b - a) * (u * u * (3 - 2 * u)), 0, 1);
    };
    for (let L = 0; L < n; L++) {
        const scale = 1 - L * (0.6 / n), phase = L * 1.3 + (Number.isFinite(t) ? t : 0) * (2.2 + L * 0.4);
        const line = [];
        for (let i = 0; i < k; i++) {
            const x = i / (k - 1);
            // fades to the middle at both ends, like the reference waves
            const env = Math.sin(Math.PI * x);
            const y = mid - Math.sin(x * Math.PI * (5 + L) + phase) * level(x) * env * scale * (mid - 1);
            line.push([x * w, y]);
        }
        out.push(line);
    }
    return out;
}
