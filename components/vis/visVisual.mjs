// visVisual — the desktop widget's Visual (services/widgets/WidgetVisuals.js) applied to a spectrum plan: the same data,
// drawn with that visual's marks. Runs after shapedPlan / visPlan and before bendPlan, so lean and bend still apply.
// Pure (no Canvas): tools/vis-visual-check.mjs. Heights and x positions always come from the plan, never from the visual.
// QML JS limits: no flat/flatMap, no rest destructuring.

const ACCENT = { role: "accent" };
const op = (o, extra) => Object.assign({}, o, extra);
const rect = (o, x, y, w, h, extra) => Object.assign({ kind: "rect", x: x, y: y, w: w, h: h, alpha: o.alpha, paint: o.paint }, extra || {});
const dot = (o, x, y, r, a) => ({ kind: "dot", x: x, y: y, r: r, alpha: o.alpha * (a === undefined ? 1 : a), paint: o.paint });
const outline = (o, width) => ({ kind: "line", points: [[o.x + 0.5, o.y + 0.5], [o.x + o.w - 0.5, o.y + 0.5],
    [o.x + o.w - 0.5, o.y + o.h - 0.5], [o.x + 0.5, o.y + o.h - 0.5], [o.x + 0.5, o.y + 0.5]], alpha: o.alpha, width: width, paint: o.paint });

export function dress(ops, visual, h) {
    if (!visual || visual === "original") return ops;
    const out = [];
    for (let i = 0; i < ops.length; i++) {
        const o = ops[i];
        if (o.kind === "line") dressLine(out, o, visual, i === 0);
        else if (o.kind === "dot") dressDot(out, o, visual, h);
        else dressBar(out, o, visual, h, i);
    }
    return out;
}

function dressBar(out, o, v, H, i) {
    const x = o.x, y = o.y, w = o.w, h = o.h, tip = o.y, floor = o.y + o.h > H - 1;   // floor bars have one tip, centred ones two
    if (h < 3 && v !== "inkform") { out.push(o); return }      // caps and resting bars stay solid
    if (o.alpha < 0.1) { out.push(v === "halftone" || v === "particle" ? dot(o, x + w / 2, y + h / 2, Math.min(w, h) * 0.25) : o); return }
    if (v === "inkform") out.push(op(o, { kind: "rrect", r: Math.min(w, h) / 2 }));
    else if (v === "stencil") {
        const pitch = 11, gap = 2;
        for (let b = y + h; b > y + 0.5; b -= pitch) {
            const t = Math.max(y, b - pitch + gap);
            if (b - t > 0.5) out.push(rect(o, x, t, w, b - t));
        }
    } else if (v === "technical") {
        const bw = Math.max(1, w * 0.4);
        out.push(rect(o, x + (w - bw) / 2, y, bw, h));
        out.push(rect(o, x, tip, w, 1));
        out.push(rect(o, x, y + h - 1, w, 1, { alpha: o.alpha * (floor ? 0.5 : 1) }));
    } else if (v === "halftone" || v === "particle") {
        const pitch = Math.max(3.5, Math.min(7, w, h * 1.2)), n = Math.max(1, Math.round(h / pitch)), part = v === "particle";
        for (let k = 0; k < n; k++) {
            const u = (k + 0.5) / n, f = floor ? u : Math.abs(u - 0.5) * 2;     // 0 at the tip(s), 1 at the base for floor bars
            const j = part ? Math.sin((i * 7 + k) * 2.39996) : 0;
            out.push(dot(o, x + w / 2 + j * w * 0.35, y + u * h, pitch * (part ? 0.24 + 0.16 * ((i + k * 2) % 3) / 2 : (floor ? 0.3 + 0.16 * f : 0.46 - 0.16 * f)), part ? 0.6 + 0.2 * ((i + k) % 3) : 1));
        }
    } else if (v === "holographic") {
        out.push(rect(o, x - 1, y, w, h, { paint: { role: "palette", index: 1 }, alpha: o.alpha * 0.55 }));
        out.push(rect(o, x + 1, y, w, h, { paint: { role: "palette", index: 2 }, alpha: o.alpha * 0.55 }));
        out.push(rect(o, x + 0.5, y, Math.max(1, w - 1), h));
    } else if (v === "editorial") {
        const bw = Math.max(1, w * 0.25);
        out.push(rect(o, x + (w - bw) / 2, y, bw, h, { alpha: o.alpha * 0.55 }));
        out.push(rect(o, x, tip, w, 3));
        if (!floor) out.push(rect(o, x, y + h - 3, w, 3));
    } else if (v === "wireframe") {
        if (w >= 3) out.push(outline(o, 1)); else out.push(rect(o, x + w / 2 - 0.5, y, 1, h));
    } else if (v === "liquid-chrome") {
        out.push(op(o, {}));
        out.push(rect(o, x + w * 0.18, y + 1, Math.max(1, w * 0.22), Math.max(1, h - 2), { paint: ACCENT, alpha: o.alpha * 0.6 }));
    } else if (v === "brutalist") {
        const step = 8, q = Math.max(step, Math.round(h / step) * step), hh = Math.min(H, q);
        out.push(rect(o, x - 0.5, floor ? H - hh : y + h / 2 - hh / 2, w + 1, hh));
    } else out.push(o);
}

function dressDot(out, o, v, H) {
    const r = o.r, x = o.x, y = o.y;
    if (o.alpha < 0.2) { out.push(o); return }
    if (v === "inkform") out.push(op(o, { r: r * 1.4 }));                      // blots that nearly touch
    else if (v === "halftone") out.push(op(o, { r: r * (0.7 + 0.75 * y / H) }));   // the screen thins towards the tip
    else if (v === "stencil") { out.push(rect(o, x - r, y - r, r * 0.8, r * 2)); out.push(rect(o, x + r * 0.2, y - r, r * 0.8, r * 2)) }
    else if (v === "technical") { out.push(rect(o, x - r, y - 0.5, r * 2, 1)); out.push(rect(o, x - 0.5, y - r, 1, r * 2)) }
    else if (v === "brutalist") out.push(rect(o, x - r, y - r, r * 2, r * 2));
    else if (v === "editorial") out.push(rect(o, x - r, y - r * 0.4, r * 2, Math.max(1, r * 0.8)));
    else if (v === "wireframe") out.push(outline({ x: x - r - 0.5, y: y - r - 0.5, w: r * 2 + 1, h: r * 2 + 1, alpha: o.alpha, paint: o.paint }, 1));
    else if (v === "holographic") { out.push(op(o, { x: x - 1, paint: { role: "palette", index: 2 }, alpha: o.alpha * 0.6 })); out.push(o) }
    else if (v === "liquid-chrome") { out.push(o); out.push(op(o, { y: y - r * 0.35, r: r * 0.45, paint: ACCENT })) }
    else if (v === "particle") out.push(op(o, { x: x + Math.sin(x * 3 + y) * r * 0.5, y: y + Math.cos(x + y * 3) * r * 0.5, r: r * 0.7 }));
    else out.push(o);
}

// points every `step` px along a polyline
function along(points, step) {
    const out = [];
    let left = 0;
    for (let i = 1; i < points.length; i++) {
        const a = points[i - 1], b = points[i], len = Math.hypot(b[0] - a[0], b[1] - a[1]);
        let d = left;
        for (; d < len; d += step) out.push([a[0] + (b[0] - a[0]) * d / len, a[1] + (b[1] - a[1]) * d / len]);
        left = d - len;
    }
    return out;
}
const shift = (pts, dx, dy) => pts.map(p => [p[0] + dx, p[1] + dy]);

function dressLine(out, o, v, lead) {
    const w = o.width || 1, pts = o.points;
    if (v === "inkform") out.push(op(o, { width: lead ? w * 1.9 : w * 0.8, cap: "round", join: "round" }));
    else if (v === "stencil") {
        const p = along(pts, 3);
        for (let i = 0; i + 1 < p.length; i += 6) out.push(op(o, { points: p.slice(i, i + 5), width: w * 1.4 }));
    } else if (v === "technical") {
        out.push(op(o, { width: 1 }));
        if (lead) { const p = along(pts, 18); for (let i = 0; i < p.length; i++) out.push(rect(o, p[i][0] - 0.5, p[i][1] - 3, 1, 6)) }
    } else if (v === "halftone" || v === "particle") {
        const part = v === "particle", p = along(pts, lead ? 5 : 8);
        for (let i = 0; i < p.length; i++) {
            const j = part ? Math.sin(i * 2.39996) * 2.5 : 0;
            out.push(dot(o, p[i][0], p[i][1] + j, (lead ? 1.7 : 1) * (part ? 0.6 + 0.3 * (i % 3) : 1)));
        }
    } else if (v === "holographic") {
        if (lead) {
            out.push(op(o, { points: shift(pts, 0, -1.6), width: 1, paint: { role: "palette", index: 1 }, alpha: 0.8 }));
            out.push(op(o, { points: shift(pts, 0, 1.6), width: 1, paint: { role: "palette", index: 2 }, alpha: 0.8 }));
        }
        out.push(o);
    } else if (v === "editorial") out.push(op(o, lead ? { width: w * 1.7 } : { width: 0.7, alpha: o.alpha * 0.5 }));
    else if (v === "wireframe") out.push(op(o, { width: 1 }));
    else if (v === "liquid-chrome") {
        out.push(op(o, { width: lead ? w * 1.8 : w, join: "round", cap: "round" }));
        if (lead) out.push(op(o, { points: shift(pts, 0, -0.7), width: 0.8, paint: ACCENT, alpha: 0.9 }));
    } else if (v === "brutalist") {
        const s = [], step = 3.5;     // fine enough to keep the scope's own zigzag
        let last = -1e9;
        for (let i = 0; i < pts.length; i++) {
            if (pts[i][0] - last < step && i < pts.length - 1) continue;
            const y = Math.round(pts[i][1] / 4) * 4;
            if (s.length) s.push([pts[i][0], s[s.length - 1][1]]);
            s.push([pts[i][0], y]);
            last = pts[i][0];
        }
        out.push(op(o, { points: s, width: lead ? 2.5 : 1, join: "miter", cap: "butt" }));
    } else out.push(o);
}
