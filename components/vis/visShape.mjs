// visShape — the desktop visualiser widget's own shape options on top of the shared plan (circuitVisPaint.visPlan,
// which stays a straight copy of evil-disco's): how many columns, falling peak caps, how heavy the bars / lines are,
// and the whole plan leaned and bent along an arc. Pure (no Canvas), so node checks it (tools/vis-shape-check.mjs).
// shape = { count: 0 (auto) | 4..160, caps: null (style default: LED on) | bool,
//           weight: 0..1 (thin 0, regular 1/3, bold 2/3, heavy 1; the names still read),
//           lean: -60..60 deg (tips sideways), bend: -180..180 deg (arc sweep: + arch ∩, - bowl ∪) }
// QML JS limits: no flat/flatMap, no rest destructuring.

import { VIS_STYLES, bars, mirror, led, spikes, dots, fallPeaks } from "./circuitVis.mjs";
import { visPlan } from "./circuitVisPaint.mjs";

// The style before `style` (right-click on the bar visualiser): undoes circuitVis.nextVisualizer. Unknown: the first one.
export function previousVisualizer(style) {
    const i = VIS_STYLES.indexOf(style);
    return VIS_STYLES[i < 0 ? 0 : (i + VIS_STYLES.length - 1) % VIS_STYLES.length];
}

const isNum = v => typeof v === "number" && Number.isFinite(v);
const INK = { role: "ink" }, ACCENT = { role: "accent" }, LINE = { role: "line" };
export const COLUMN_STYLES = ["bars", "mirror", "led", "spikes", "dots"];
export const CAP_STYLES = ["bars", "mirror", "spikes", "led"];
// fill: the share of a column a bar takes (0 = the bar's own 2 px gap); line: line-width factor; dot / spike scale
export const WEIGHTS = {
    thin: { fill: 0.4, line: 0.6, dot: 0.7, spike: 0.25 },
    regular: { fill: 0, line: 1, dot: 1, spike: 0.45 },
    bold: { fill: 0.82, line: 1.8, dot: 1.35, spike: 0.75 },
    heavy: { fill: 1, line: 3, dot: 1.6, spike: 0.95 }
};

// weight t (0..1) between the named stops; t = 1/3 is the style's own look (bars keep their 2 px gap)
const STOPS = [WEIGHTS.thin, { fill: 0.7, line: 1, dot: 1, spike: 0.45 }, WEIGHTS.bold, WEIGHTS.heavy];
const W_NAMES = { thin: 0, regular: 1 / 3, bold: 2 / 3, heavy: 1 };
export function weightT(v) {
    if (typeof v === "string" && W_NAMES[v] !== undefined) return W_NAMES[v];
    const n = Number(v);
    return v === null || v === undefined || v === "" || !Number.isFinite(n) ? 1 / 3 : Math.max(0, Math.min(1, n));
}
export function weightAt(t) {
    if (Math.abs(t - 1 / 3) < 0.005) return WEIGHTS.regular;
    const f = Math.max(0, Math.min(1, t)) * 3, i = Math.min(2, Math.floor(f)), u = f - i, a = STOPS[i], b = STOPS[i + 1];
    const mix = k => a[k] + (b[k] - a[k]) * u;
    return { fill: mix("fill"), line: mix("line"), dot: mix("dot"), spike: mix("spike") };
}

export function normShape(s) {
    const o = s || {};
    const num = (v, lo, hi, d) => (v === null || v === undefined || v === "" || !Number.isFinite(Number(v))) ? d : Math.max(lo, Math.min(hi, Number(v)));
    const count = Math.round(num(o.count, 0, 160, 0));
    return {
        count: count > 0 ? Math.max(4, count) : 0,
        caps: o.caps === true || o.caps === "on" ? true : o.caps === false || o.caps === "off" ? false : null,
        weight: weightT(o.weight),
        lean: num(o.lean, -60, 60, 0),
        bend: num(o.bend, -180, 180, 0)
    };
}
// the way from the levels last shown to the new ones, once a sound sample: 1 = at once. An animation between two samples would
// have Qt draw every frame instead of every sample
export function ease(was, now, k) {
    const n = now || [];
    return Array.from({ length: n.length }, (_, i) => {
        const to = Number(n[i]) || 0, from = was && was.length === n.length ? Number(was[i]) || 0 : to;
        return from + (to - from) * k;
    });
}
// nothing set: draw exactly as the bar does (SpectrumVis keeps its old path)
export function isPlain(s) {
    const n = normShape(s);
    return n.count === 0 && n.caps === null && Math.abs(n.weight - 1 / 3) < 0.005 && n.lean === 0 && n.bend === 0;
}
export function capsOn(style, s) {
    const n = normShape(s);
    return CAP_STYLES.indexOf(style) >= 0 && (n.caps === null ? style === "led" : n.caps);
}
// the columns a style draws across w (the bar's own counts when count is auto)
export function columns(style, w, s) {
    const n = normShape(s).count;
    if (n > 0) return n;
    if (style === "spikes") return Math.max(8, Math.round(w / 4));
    if (style === "bars" || style === "mirror") return Math.max(6, Math.round(w / 7));
    return Math.max(6, Math.round(w / 6));
}
// the peaks after one tick for the columns a style draws (call once per paint while caps show)
export function stepPeaks(style, levels, peaks, w, s) {
    return fallPeaks(levels, peaks, columns(style, w, s), 0.04);
}

// The plan in a w × h box (x along the music, y = 0 tip … h base) with count / caps / weight applied.
export function shapedPlan(style, levels, w, h, o, shape, peaks) {
    const s = normShape(shape), wt = weightAt(s.weight), n = columns(style, w, s);
    const caps = capsOn(style, s) && Array.isArray(peaks);
    let plan;
    if (style === "bars" || style === "mirror") {
        const pitch = w / n, gap = wt.fill > 0 ? pitch * (1 - wt.fill) : Math.min(2, pitch * 0.3);
        const list = style === "bars" ? bars(levels, w, h, n, gap) : mirror(levels, w, h, n, gap);
        plan = list.map(b => ({ kind: "rrect", x: b.x, y: b.y, w: b.w, h: b.h, r: Math.min(1.5, b.w / 2), alpha: 1, paint: INK }));
        if (caps) plan = plan.concat(capOps(style, list.map(b => [b.x, b.w]), peaks, h, wt));
    } else if (style === "led") {
        plan = led(levels, w, h, n, (o && o.rows) || 5, caps ? peaks : null).map(c => ({
            kind: "rect", x: c.x, y: c.y, w: c.w, h: c.h,
            alpha: c.kind === "off" ? 0.08 : c.kind === "cap" ? 1 : 0.55 + 0.4 * c.s / c.of,
            paint: c.kind === "cap" ? ACCENT : INK
        }));
    } else if (style === "spikes") {
        const pitch = w / n, bw = Math.max(1, pitch * wt.spike);
        const list = spikes(levels, w, h, n).map((b, i) => ({ x: i * pitch + (pitch - bw) / 2, y: b.y, w: bw, h: b.h }));
        plan = list.map(b => ({ kind: "rect", x: b.x, y: b.y, w: b.w, h: b.h, alpha: 0.5 + 0.5 * (b.h / h), paint: INK }));
        if (caps) plan = plan.concat(capOps("spikes", list.map(b => [b.x, b.w]), peaks, h, wt));
    } else if (style === "dots") {
        plan = dots(levels, w, h, n, (o && o.rows) || 4).map(d => ({
            kind: "dot", x: d.x, y: d.y, r: Math.min(Math.min(w / n, h / ((o && o.rows) || 4)) / 2, d.r * wt.dot),
            alpha: d.lit ? 1 : 0.12, paint: d.lit ? INK : LINE
        }));
    } else {
        plan = visPlan(style, levels, w, h, o).map(op => op.kind === "line"
            ? Object.assign({}, op, { width: (isNum(op.width) ? op.width : 1) * wt.line, cap: wt.line > 1.2 ? "round" : op.cap, join: wt.line > 1.2 ? "round" : op.join })
            : op);
    }
    return plan;
}

// a falling peak cap over each column: on the floor's bars above the bar, on the centred ones both ways
function capOps(style, cols, peaks, h, wt) {
    const ch = Math.max(1.5, 1.5 * wt.line), out = [];
    for (let i = 0; i < cols.length; i++) {
        const pk = Math.max(0, Math.min(1, Number(peaks[i]) || 0));
        if (pk < 0.04) continue;
        const x = cols[i][0], w = cols[i][1];
        if (style === "bars") {
            out.push({ kind: "rect", x: x, y: Math.max(0, h - pk * h - ch - 2), w: w, h: ch, alpha: 1, paint: ACCENT });
        } else {
            const half = pk * (h - 2) / 2;
            out.push({ kind: "rect", x: x, y: Math.max(0, h / 2 - half - ch - 1.5), w: w, h: ch, alpha: 1, paint: ACCENT });
            out.push({ kind: "rect", x: x, y: Math.min(h - ch, h / 2 + half + 1.5), w: w, h: ch, alpha: 1, paint: ACCENT });
        }
    }
    return out;
}

// local rounded-rect outline (enough points for a bent bar to keep its round corners)
function rrectPoints(x, y, w, h, r) {
    const rr = Math.max(0, Math.min(isNum(r) ? r : 0, w / 2, h / 2));
    if (rr < 0.5) return [[x, y], [x + w, y], [x + w, y + h], [x, y + h]];
    const out = [], arc = (cx, cy, a0) => { for (let i = 0; i <= 3; i++) { const a = a0 + (Math.PI / 2) * i / 3; out.push([cx + rr * Math.cos(a), cy + rr * Math.sin(a)]) } };
    arc(x + w - rr, y + rr, -Math.PI / 2); arc(x + w - rr, y + h - rr, 0); arc(x + rr, y + h - rr, Math.PI / 2); arc(x + rr, y + rr, Math.PI);
    return out;
}
// an edge split so it follows the arc (a straight chord would cut across it). Only the run along x counts: for a fixed
// x the map is linear in y (base + normal × depth), so a column's vertical sides stay exactly straight
function densify(pts, step) {
    const out = [];
    for (let i = 0; i < pts.length; i++) {
        const a = pts[i], b = pts[(i + 1) % pts.length];
        out.push(a);
        const k = Math.floor(Math.abs(b[0] - a[0]) / step);
        for (let j = 1; j < k; j++) out.push([a[0] + (b[0] - a[0]) * j / k, a[1] + (b[1] - a[1]) * j / k]);
    }
    return out;
}

// The mapping lean + bend make of the box: (x, y) local → [x, y] in the same w × h box, everything kept inside it.
// Lean shears the tips sideways by tan(lean) × their height (squeezed so they stay in the box); bend lays the base
// on an arc of the given sweep (arch: columns fan out; bowl: they lean in) with the plan's height along its normals.
// the last map is kept: it only changes with the box or the shape, not with the music (bendPlan runs every frame)
let mapKey = "", mapFn = null;
export function shapeMap(w, h, shape) {
    const s = normShape(shape), key = w + "|" + h + "|" + s.lean + "|" + s.bend;
    if (key !== mapKey || !mapFn) { mapFn = buildMap(w, h, s); mapKey = key; }
    return mapFn;
}
function buildMap(w, h, s) {
    const tl = Math.tan(s.lean * Math.PI / 180), th = Math.abs(s.bend) * Math.PI / 180;
    if (th < 1e-3) {
        const shift = Math.min(w * 0.8, Math.abs(tl) * h), sx = (w - shift) / w, ox = tl < 0 ? shift : 0;
        const vx = tl * (shift / Math.max(1e-6, Math.abs(tl) * h));
        return withCol((x, y) => [x * sx + ox + vx * (h - y), y], x => [x * sx + ox, h, vx, -1]);
    }
    const raw = arcMap(w, h, s, tl, th);
    // fit the full-height outline (static for a given box and shape, so the drawing never pulses with the music)
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    for (let i = 0; i <= 32; i++) for (const yy of [0, h]) {
        const p = raw(w * i / 32, yy);
        x0 = Math.min(x0, p[0]); y0 = Math.min(y0, p[1]); x1 = Math.max(x1, p[0]); y1 = Math.max(y1, p[1]);
    }
    const k = Math.min(1, w / Math.max(1e-6, x1 - x0), h / Math.max(1e-6, y1 - y0));
    const ox = (w - (x1 - x0) * k) / 2 - x0 * k, oy = h - (y1 - y0) * k - y0 * k;
    return withCol((x, y) => { const p = raw(x, y); return [p[0] * k + ox, p[1] * k + oy] },
                   x => { const c = raw.col(x); return [c[0] * k + ox, c[1] * k + oy, c[2] * k, c[3] * k] });
}
// m(x, y) → [x, y]; m.col(x) → [ax, ay, vx, vy] with m(x, y) = [ax + vx (h - y), ay + vy (h - y)]: for a fixed x the map is
// linear in y, so a column's corners share one evaluation (the trig) instead of one each
function withCol(m, col) { m.col = col; return m }

function arcMap(w, h, s, tl, th) {
    const half = th / 2, arch = s.bend > 0, tq = Math.tan(th / 4);
    // as wide as the box allows: the arc's sag takes height from the columns, the columns keep at least 30 % of it.
    // arch: the middle column tops out at sag + reach, the end ones splay out by reach × sin(half);
    // bowl: the middle sits on the floor, the end columns rise from the sag and lean in (reach × cos(half) up)
    const reach = Math.max(0.3 * h, Math.min(0.8 * h, h - (w / 2) * tq));
    const c = arch ? Math.max(8, Math.min(w - 2 * reach * Math.sin(half), 2 * (h - reach) / tq))
                   : Math.max(8, Math.min(w, 2 * Math.max(0.2 * h, h - reach * Math.cos(half)) / tq));
    const R = c / (2 * Math.sin(half)), cx = w / 2;
    const cy = arch ? h + R * Math.cos(half) : h - R;
    // per x: the base on the arc and the direction a unit of (h - y) moves along (outward normal + lean × tangent)
    const col = x => {
        const phi = -half + (x / w) * th, sn = Math.sin(phi), cs = Math.cos(phi), u = reach / h;
        const nx = arch ? sn : -sn, ny = -cs, tx = cs, ty = arch ? sn : -sn;
        return [cx + R * sn, arch ? cy - R * cs : cy + R * cs, (nx + tx * tl) * u, (ny + ty * tl) * u];
    };
    return withCol((x, y) => { const c = col(x), d = h - y; return [c[0] + c[2] * d, c[1] + c[3] * d] }, col);
}

// The plan with lean / bend applied (unchanged when both are 0); rects become polygons, lines keep their widths.
// Runs every frame on Quickshell's JS engine, where allocations are what costs: the plan is built fresh per frame by
// shapedPlan / visPlan, so its ops are bent in place (no copies, no closures over arrays, plain for loops).
export function bendPlan(plan, w, h, shape) {
    const s = normShape(shape);
    if (s.lean === 0 && s.bend === 0) return plan;
    const m = shapeMap(w, h, s), step = s.bend !== 0 ? 6 : 1e9, list = Array.isArray(plan) ? plan : [];
    for (let i = 0; i < list.length; i++) {
        const op = list[i];
        if (op.kind === "dot") { const c = m(op.x, op.y); op.x = c[0]; op.y = c[1] }
        else if (op.kind === "line" || op.kind === "poly") op.points = mapAll(op.points, m);
        else if (op.kind === "rrect" || op.kind === "rect") {
            // corners under 2 px read the same square (and a bent bar then costs 4 points, not 16)
            const x = op.x, y = op.y, x1 = op.x + op.w, y1 = op.y + op.h;
            let pts;
            if (op.kind === "rrect" && op.r >= 2) pts = mapAll(densify(rrectPoints(x, y, op.w, op.h, op.r), step), m);
            else if (op.w <= step) {
                const a = m.col(x), b = m.col(x1), d0 = h - y, d1 = h - y1;
                pts = [[a[0] + a[2] * d0, a[1] + a[3] * d0], [b[0] + b[2] * d0, b[1] + b[3] * d0],
                       [b[0] + b[2] * d1, b[1] + b[3] * d1], [a[0] + a[2] * d1, a[1] + a[3] * d1]];
            }
            else pts = mapAll(densify([[x, y], [x1, y], [x1, y1], [x, y1]], step), m);
            op.kind = "poly"; op.points = pts;
        }
    }
    return list;
}
function mapAll(pts, m) {
    const out = new Array(pts.length);
    for (let i = 0; i < pts.length; i++) out[i] = m(pts[i][0], pts[i][1]);
    return out;
}
