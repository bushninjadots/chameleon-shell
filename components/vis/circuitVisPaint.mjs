// Ported from evil-disco/lib/circuitVisPaint.mjs (same author, 2026-11-27) — keep the two in sync; only the flat strands are ours.
// One display list for the sound visualiser, shared by the bar (circuit/live/bar) and the
// screen frame's rail (circuit/live/CircuitFrameBody.qml). The bar paints `visPlan` straight
// into its box; the rail maps the same plan onto one run of the frame's edge, so every style
// keeps the bar's own proportions, colours, alphas and line widths instead of a simplified
// copy. Pure (no Canvas at plan time), so node tests the shapes; paintOps is the one shared
// painter and only needs the Canvas context. QML JS limits: no flat/flatMap, no rest
// destructuring.

import { bars, mirror, strands, strandLines, led, spikes, dots, scope } from "./circuitVis.mjs";
import { waveLayers } from "./circuitMotion.mjs";

const isNum = v => typeof v === "number" && Number.isFinite(v);
const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const levelList = levels => Array.isArray(levels) ? levels : [];

// paint roles, shared (never mutated) so a plan of thousands of cells stays cheap
const INK = { role: "ink" }, ACCENT = { role: "accent" }, LINE = { role: "line" };
const palette = index => ({ role: "palette", index });

// the bar's wave layers (circuit/live/bar/WaveLines.qml): the front one strongest
export const waveLayerAlpha = i => i === 0 ? 0.95 : 0.55 - i * 0.1;
export const waveLayerWidth = i => i === 0 ? 1.8 : 1.1;

// waves: the bar's four layered curves, each in the palette's own colour. → line ops
export function wavePlan(levels, w, h, layers, t, samples) {
    const n = Number.isInteger(layers) && layers > 0 ? layers : 4;
    // A sample every 6 px: the curves are at most a bar's height tall and drawn with round joins,
    // so this is as smooth to the eye as every 3 px. On the bar's line (1920 px, 4 layers) every
    // 3 px was ~2,600 lineTo calls into a CPU Canvas 20 times a second, the largest single share
    // of the shell's main-thread time while music played.
    const k = Number.isInteger(samples) && samples > 1 ? samples : Math.max(16, Math.round(w / 6));
    const lines = waveLayers(levelList(levels), w, h, n, isNum(t) ? t : 0, k);
    const out = [];
    for (let i = 0; i < lines.length; i++) {
        out.push({
            kind: "line", points: lines[i],
            alpha: waveLayerAlpha(i), width: waveLayerWidth(i),
            cap: "round", join: "round", paint: palette(i)
        });
    }
    return out;
}

// The bar's style as shapes in a w × h box: x along the music, y from the tip (0) to the
// floor/base (h). Exactly the parameters BarVisualizer/WaveLines use, so one plan serves
// both. o = { t, peaks, layers, samples }; unknown styles fall back to scope, as the bar
// does. → [{ kind: "rrect" | "rect" | "dot" | "line", …, alpha, paint }]
export function visPlan(style, levels, w, h, o) {
    const lv = levelList(levels), opt = o || {};
    const t = isNum(opt.t) ? opt.t : 0;

    if (style === "waves")
        return wavePlan(lv, w, h, opt.layers, t, opt.samples);

    if (style === "bars" || style === "mirror") {
        const n = Math.max(6, Math.round(w / 7));
        const list = style === "bars" ? bars(lv, w, h, n, 2) : mirror(lv, w, h, n, 2);
        return list.map(b => ({
            kind: "rrect", x: b.x, y: b.y, w: b.w, h: b.h,
            r: Math.min(1.5, b.w / 2), alpha: 1, paint: INK
        }));
    }

    if (style === "strands") {
        // opt.flat: for paintOps alone, which takes the points as two lists (no array for each point, 30 times a second)
        const l = opt.flat ? strandLines(lv, w, h, 7, t) : null, s = l ? l.ys : strands(lv, w, h, 7, t);
        const out = [];
        for (let i = 0; i < s.length; i++)
            out.push({
                kind: "line", points: l ? null : s[i], xs: l ? l.xs : null, ys: l ? s[i] : null,
                alpha: i === 0 ? 1 : 0.2 + 0.5 * (1 - i / s.length),
                width: i === 0 ? 1.8 : 1,
                paint: INK
            });
        return out;
    }

    if (style === "led") {
        const cells = led(lv, w, h, Math.max(6, Math.round(w / 6)), 5, opt.peaks);
        return cells.map(c => ({
            kind: "rect", x: c.x, y: c.y, w: c.w, h: c.h,
            alpha: c.kind === "off" ? 0.08 : c.kind === "cap" ? 1 : 0.55 + 0.4 * c.s / c.of,
            paint: c.kind === "cap" ? ACCENT : INK
        }));
    }

    if (style === "spikes") {
        return spikes(lv, w, h, Math.max(8, Math.round(w / 4))).map(b => ({
            kind: "rect", x: b.x, y: b.y, w: b.w, h: b.h,
            alpha: 0.5 + 0.5 * (b.h / h), paint: INK
        }));
    }

    if (style === "dots") {
        return dots(lv, w, h, Math.max(6, Math.round(w / 6)), 4).map(d => ({
            kind: "dot", x: d.x, y: d.y, r: d.r,
            alpha: d.lit ? 1 : 0.12, paint: d.lit ? INK : LINE
        }));
    }

    return [{
        kind: "line", points: scope(lv, w, h),
        alpha: 1, width: 1.8, paint: INK
    }];
}

// ── mapping a plan onto a run of the frame's edge ─────────────────────────────────────────

// local rounded-rect outline, enough points that the mapped corners stay round
function roundedCorners(x, y, w, h, r) {
    const rr = Math.max(0, Math.min(isNum(r) ? r : 0, w / 2, h / 2));
    if (rr < 0.01)
        return [[x, y], [x + w, y], [x + w, y + h], [x, y + h]];
    const out = [];
    const arc = (cx, cy, a0) => {
        for (let i = 0; i <= 4; i++) {
            const a = a0 + (Math.PI / 2) * i / 4;
            out.push([cx + rr * Math.cos(a), cy + rr * Math.sin(a)]);
        }
    };
    arc(x + w - rr, y + rr, -Math.PI / 2);
    arc(x + w - rr, y + h - rr, 0);
    arc(x + rr, y + h - rr, Math.PI / 2);
    arc(x + rr, y + rr, Math.PI);
    return out;
}

function fallbackNormals(base) {
    const out = [];
    for (let i = 0; i < base.length; i++) {
        const a = base[Math.max(0, i - 1)], b = base[Math.min(base.length - 1, i + 1)];
        const dx = b[0] - a[0], dy = b[1] - a[1], len = Math.hypot(dx, dy) || 1;
        out.push([-dy / len, dx / len]);
    }
    return out;
}

// Resample a polyline [[x, y], ...] into a run { base, normals, env, length } for mapRunPlan.
// Left-to-right top bar segments produce downward normals (0, 1) into the desktop; pass
// `dir: -1` for bottom non-wing bars so normals point upward into the desktop.
export function lineToRun(points, opts) {
    const src = Array.isArray(points) ? points : [];
    const opt = opts || {};
    const step = isNum(opt.step) && opt.step >= 2 ? opt.step : 5;
    const edgeFade = isNum(opt.edgeFade) && opt.edgeFade > 0 ? opt.edgeFade : 0.12;
    const suppressVertical = !!opt.suppressVertical;
    const s = opt.dir === -1 ? -1 : 1;
    if (src.length < 2)
        return { base: [], normals: [], env: [], length: 0 };
    const pts = [];
    let totalLen = 0;
    for (let i = 1; i < src.length; i++) {
        const a = src[i - 1], b = src[i];
        const dx = b[0] - a[0], dy = b[1] - a[1];
        const len = Math.hypot(dx, dy);
        if (len < 1e-6) continue;
        totalLen += len;
        const nx = (-dy / len) * s || 0, ny = (dx / len) * s || 0;
        const n = Math.max(1, Math.round(len / step));
        for (let k = (pts.length ? 1 : 0); k <= n; k++) {
            const t = k / n;
            pts.push({ x: a[0] + dx * t, y: a[1] + dy * t, nx, ny });
        }
    }
    const n = pts.length;
    if (n < 2)
        return { base: [], normals: [], env: [], length: 0 };
    const fadeFrac = totalLen > 0 ? Math.min(edgeFade, 28 / totalLen) : edgeFade;
    const base = [], normals = [], env = [];
    let length = 0;
    for (let i = 0; i < n; i++) {
        const p = pts[i];
        if (i > 0)
            length += Math.hypot(p.x - pts[i - 1].x, p.y - pts[i - 1].y);
        const t = i / (n - 1);
        const fade = clamp(Math.min(t, 1 - t) / fadeFrac, 0, 1);
        let e = fade * fade * (3 - 2 * fade);
        if (suppressVertical) {
            const hFade = clamp((Math.abs(p.ny) - 0.76) / 0.16, 0, 1);
            e *= hFade * hFade * (3 - 2 * hFade);
        }
        base.push([p.x, p.y]);
        normals.push([p.nx, p.ny]);
        env.push(e);
    }
    return { base, normals, env, length };
}

// Map a local plan (w × h, y = h at the base, y = 0 at the tip) onto a frameVis run:
// x follows the walked base, (h - y) reaches `reach` × the run's end fade along its normal.
// When `opts.centered` is true, y = h/2 sits on the base and oscillates ±reach/2 around it.
// `h` is the height the plan was built for (the run's reach).
// → { ops (absolute coords), gradient: [x0, y0, x1, y1], length }
export function mapRunPlan(plan, run, reach, h, opts) {
    const base = run && Array.isArray(run.base) ? run.base : [];
    if (base.length < 2)
        return { ops: [], gradient: [0, 0, 1, 0], length: 0 };
    const centered = !!(opts && opts.centered);
    const normals = Array.isArray(run.normals) && run.normals.length === base.length
        ? run.normals : fallbackNormals(base);
    const env = Array.isArray(run.env) && run.env.length === base.length
        ? run.env : base.map(() => 1);
    const dist = [0];
    for (let i = 1; i < base.length; i++)
        dist.push(dist[i - 1] + Math.hypot(base[i][0] - base[i - 1][0], base[i][1] - base[i - 1][1]));
    const length = dist[dist.length - 1];
    const full = isNum(reach) ? Math.max(0, reach) : 0;
    const planH = isNum(h) && h > 0 ? h : planHeight(plan);

    const at = (x, y) => {
        const d = clamp(isNum(x) ? x : 0, 0, length);
        let lo = 0, hi = dist.length - 1;
        while (hi - lo > 1) {
            const mid = (lo + hi) >> 1;
            if (dist[mid] <= d) lo = mid;
            else hi = mid;
        }
        const seg = dist[hi] - dist[lo], f = seg > 1e-6 ? (d - dist[lo]) / seg : 0;
        const bx = base[lo][0] + (base[hi][0] - base[lo][0]) * f;
        const by = base[lo][1] + (base[hi][1] - base[lo][1]) * f;
        const nx = normals[lo][0] + (normals[hi][0] - normals[lo][0]) * f;
        const ny = normals[lo][1] + (normals[hi][1] - normals[lo][1]) * f;
        const e = env[lo] + (env[hi] - env[lo]) * f;
        const localY = isNum(y) ? y : (centered ? planH / 2 : planH);
        const depth = centered
            ? ((planH / 2 - localY) / planH) * full * e
            : ((planH - localY) / planH) * full * e;
        return [bx + nx * depth, by + ny * depth];
    };

    const ops = [];
    for (const op of Array.isArray(plan) ? plan : []) {
        if (op.kind === "line") {
            ops.push(Object.assign({}, op, { points: op.points.map(p => at(p[0], p[1])) }));
        } else if (op.kind === "dot") {
            const c = at(op.x, op.y);
            ops.push(Object.assign({}, op, { x: c[0], y: c[1] }));
        } else if (op.kind === "rrect") {
            ops.push(Object.assign({}, op, {
                kind: "poly", points: roundedCorners(op.x, op.y, op.w, op.h, op.r).map(p => at(p[0], p[1]))
            }));
        } else if (op.kind === "rect") {
            ops.push(Object.assign({}, op, {
                kind: "poly", points: [[op.x, op.y], [op.x + op.w, op.y], [op.x + op.w, op.y + op.h], [op.x, op.y + op.h]].map(p => at(p[0], p[1]))
            }));
        }
    }
    const a = at(0, planH), b = at(length, planH);
    return { ops, gradient: [a[0], a[1], b[0], b[1]], length };
}

// the plan's local height when the caller did not say: the lowest local y any op reaches
function planHeight(plan) {
    let h = 0;
    for (const op of Array.isArray(plan) ? plan : []) {
        if (op.kind === "dot") h = Math.max(h, isNum(op.y) ? op.y : 0);
        else if (isNum(op.y) && isNum(op.h)) h = Math.max(h, op.y + op.h);
    }
    return h > 0 ? h : 1;
}

// ── the shared painter ───────────────────────────────────────────────────────────────────

// Paint a plan into a Canvas context. palette is CircuitStyle.visColours; o = { line,
// gradient }. `ink` is the bar's gradient across the width (or its one colour), `accent`
// the palette's last colour, `line` the trace, `palette[i]` a wave layer's own colour.
export function paintOps(g, ops, paletteColours, o) {
    if (!g) return;
    const c = Array.isArray(paletteColours) ? paletteColours : [];
    const opt = o || {};
    const accentColour = c.length ? String(c[c.length - 1]) : "#ffffff";
    const lineColour = opt.line !== undefined ? String(opt.line) : String(c[0] || accentColour);
    let inkColour;
    if (c.length > 1 && Array.isArray(opt.gradient) && opt.gradient.length === 4 && typeof g.createLinearGradient === "function") {
        const grad = g.createLinearGradient(opt.gradient[0], opt.gradient[1], opt.gradient[2], opt.gradient[3]);
        for (let i = 0; i < c.length; i++)
            grad.addColorStop(i / (c.length - 1), String(c[i]));
        inkColour = grad;
    } else {
        inkColour = String(c[0] || accentColour);
    }
    const colourOf = p => {
        const role = p && p.role;
        if (role === "accent") return accentColour;
        if (role === "line") return lineColour;
        if (role === "palette") return String(c[Math.max(0, p.index) % Math.max(1, c.length)] || accentColour);
        return inkColour;
    };
    for (const op of Array.isArray(ops) ? ops : []) {
        g.globalAlpha = isNum(op.alpha) ? clamp(op.alpha, 0, 1) : 1;
        const paint = colourOf(op.paint);
        if (op.kind === "line") {
            // the bar's own defaults for strands/scope; the waves ask for round ends
            g.lineJoin = op.join || "miter";
            g.lineCap = op.cap || "butt";
            g.strokeStyle = paint;
            g.lineWidth = isNum(op.width) ? op.width : 1;
            g.beginPath();
            const p = op.points || [], n = p.length, xs = op.xs, ys = op.ys;
            if (xs) {
                g.moveTo(xs[0], ys[0]);
                for (let i = 1; i < xs.length; i++) g.lineTo(xs[i], ys[i]);
            } else if (n) {
                g.moveTo(p[0][0], p[0][1]);
                for (let i = 1; i < n; i++) { const q = p[i]; g.lineTo(q[0], q[1]); }
            }
            g.stroke();
        } else if (op.kind === "dot") {
            g.fillStyle = paint;
            g.beginPath();
            g.arc(op.x, op.y, op.r, 0, 2 * Math.PI);
            g.fill();
        } else {
            g.fillStyle = paint;
            g.beginPath();
            if (op.kind === "rrect") {
                g.roundedRect(op.x, op.y, op.w, op.h, op.r, op.r);
            } else if (op.kind === "rect") {
                g.rect(op.x, op.y, op.w, op.h);
            } else if (op.kind === "poly") {
                const p = op.points;
                if (p.length) {
                    g.moveTo(p[0][0], p[0][1]);
                    for (let i = 1; i < p.length; i++) g.lineTo(p[i][0], p[i][1]);
                    g.closePath();
                }
            }
            g.fill();
        }
    }
    g.globalAlpha = 1;
}
