#!/usr/bin/env node
// vis-visual-check — components/vis/visVisual.mjs: a desktop widget Visual changes a spectrum's marks, never its reading.
// Every style × visual: finite, inside the box, the same height per column, and different from Original.
import { fileURLToPath } from "node:url";
const load = p => import(fileURLToPath(new URL("../components/vis/" + p, import.meta.url)));
const VS = await load("visShape.mjs"), VV = await load("visVisual.mjs");
const W = 340, H = 120, lv = Array.from({ length: 32 }, (_, i) => 0.15 + 0.8 * Math.abs(Math.sin(i * 0.7)));
const STYLES = ["bars", "mirror", "led", "spikes", "dots", "waves", "strands", "scope"];
const VISUALS = ["inkform", "stencil", "technical", "halftone", "holographic", "editorial", "wireframe", "liquid-chrome", "brutalist", "particle"];
let failed = 0;
const ok = (c, name, extra) => { if (!c) { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra).slice(0, 300))) } };
const ext = ops => {
    let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
    const add = (a, b, c, d) => { x0 = Math.min(x0, a); y0 = Math.min(y0, b); x1 = Math.max(x1, c); y1 = Math.max(y1, d) };
    for (const o of ops) {
        if (o.points) for (const p of o.points) add(p[0], p[1], p[0], p[1]);
        else if (o.kind === "dot") add(o.x - o.r, o.y - o.r, o.x + o.r, o.y + o.r);
        else add(o.x, o.y, o.x + o.w, o.y + o.h);
    }
    return { x0, y0, x1, y1 };
};
const plan = (st, l) => VS.shapedPlan(st, l || lv, W, H, { t: 1, layers: 3, samples: 80, rows: st === "led" ? 13 : 15 }, {}, null);
const base = plan("bars");
ok(VV.dress(base, "original", H) === base && VV.dress(base, "", H) === base, "Original passes the plan through untouched");
for (const st of STYLES) for (const v of VISUALS) {
    const p = plan(st), d = VV.dress(p, v, H), b = ext(d), n = st + " / " + v;
    ok(d.length > 0 && [b.x0, b.y0, b.x1, b.y1].every(Number.isFinite), n + ": draws finite marks", b);
    ok(b.x0 >= -4 && b.y0 >= -4 && b.x1 <= W + 4 && b.y1 <= H + 4, n + ": stays in the box", b);
    ok(JSON.stringify(d) !== JSON.stringify(p), n + ": differs from Original");
    ok(d.length < 9000, n + ": bounded mark count", d.length);
    ok(d.every(o => o.alpha > 0 && o.alpha <= 1 && o.paint && o.paint.role), n + ": every mark has ink");
}
// one column at a time: the drawn height still says the level (brutalist rounds to its 8 px block; dots end on their row)
for (const v of VISUALS) for (const level of [0.2, 0.5, 0.9]) {
    const one = [{ kind: "rrect", x: 10, y: H - level * H, w: 6, h: level * H, r: 1.5, alpha: 1, paint: { role: "ink" } }];
    const b = ext(VV.dress(one, v, H));
    ok(Math.abs((H - b.y0) - level * H) <= 5, v + ": height follows the level " + level, { drawn: H - b.y0, want: level * H });
}
console.log(failed ? failed + " failed" : "PASS vis-visual-check: " + STYLES.length + " styles x " + VISUALS.length + " visuals");
process.exit(failed ? 1 : 0);
