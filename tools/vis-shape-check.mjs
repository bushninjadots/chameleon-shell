#!/usr/bin/env node
// vis-shape-check — components/vis/visShape.mjs: the desktop visualiser widget's count / caps / thickness / lean / bend.
// Every style, every option: the drawing stays inside its box, leans and bends the right way, keeps the bar's own
// look when nothing is set.
import { fileURLToPath } from "node:url";
const VS = await import(fileURLToPath(new URL("../components/vis/visShape.mjs", import.meta.url)));
const CV = await import(fileURLToPath(new URL("../components/vis/circuitVis.mjs", import.meta.url)));
const VP = await import(fileURLToPath(new URL("../components/vis/circuitVisPaint.mjs", import.meta.url)));
let failed = 0;
const ok = (c, name, extra) => { if (c) console.log("PASS " + name); else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra).slice(0, 300))) } };
const lv = Array.from({ length: 32 }, (_, i) => 0.15 + 0.8 * Math.abs(Math.sin(i * 0.7)));
const STYLES = ["bars", "mirror", "led", "spikes", "dots", "waves", "strands", "scope"];
const W = 320, H = 120;
const pts = ops => { const o = []; for (const op of ops) { if (op.points) for (const p of op.points) o.push(p); else if (op.kind === "dot") o.push([op.x, op.y]); else if (op.w !== undefined) o.push([op.x, op.y], [op.x + op.w, op.y + op.h]) } return o };
const box = ops => { let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9; for (const p of pts(ops)) { x0 = Math.min(x0, p[0]); y0 = Math.min(y0, p[1]); x1 = Math.max(x1, p[0]); y1 = Math.max(y1, p[1]) } return { x0, y0, x1, y1 } };
const inside = (b, pad) => b.x0 >= -pad && b.y0 >= -pad && b.x1 <= W + pad && b.y1 <= H + pad;

// the bar visualiser's clicks: left = next style, right = the one before, so one always undoes the other
ok(CV.VIS_STYLES.every(s => VS.previousVisualizer(CV.nextVisualizer(s)) === s && CV.nextVisualizer(VS.previousVisualizer(s)) === s), "previous style undoes next style, for every style");
ok(VS.previousVisualizer(CV.VIS_STYLES[0]) === CV.VIS_STYLES[CV.VIS_STYLES.length - 1], "previous wraps from the first style to the last");
ok(VS.previousVisualizer("nope") === CV.VIS_STYLES[0] && VS.previousVisualizer(undefined) === CV.VIS_STYLES[0], "previous of an unknown style is the first one");

ok(VS.isPlain({}) && VS.isPlain(null) && VS.isPlain({ count: 0, weight: "regular", lean: 0, bend: 0 }), "nothing set is plain (the bar's own drawing)");
ok(!VS.isPlain({ lean: 10 }) && !VS.isPlain({ caps: false }), "any option set leaves the plain path");
ok(JSON.stringify(VS.shapedPlan("bars", lv, W, H, {}, {}, null)) === JSON.stringify(VP.visPlan("bars", lv, W, H, {})), "bars with no options match the shared plan exactly");
ok(String(VS.ease([0, 1], [1, 0], 0.5)) === "0.5,0.5" && String(VS.ease([], [0.4], 0.5)) === "0.4" && VS.ease([1], [], 0.5).length === 0 && String(VS.ease([0], [1], 1)) === "1", "levels are eased per sample, and start and stop at once");
ok(VS.normShape({ count: 2 }).count === 4 && VS.normShape({ count: 999 }).count === 160 && VS.normShape({ lean: 90 }).lean === 60 && VS.normShape({ bend: -400 }).bend === -180, "values clamp to their ranges");

for (const n of [8, 24, 64, 128]) {
    const p = VS.shapedPlan("bars", lv, W, H, {}, { count: n }, null);
    ok(p.length === n && box(p).x1 <= W + 0.01, "count " + n + ": that many bars, inside the width", { len: p.length, b: box(p) });
}
const thin = VS.shapedPlan("bars", lv, W, H, {}, { count: 16, weight: "thin" }, null)[0].w;
const heavy = VS.shapedPlan("bars", lv, W, H, {}, { count: 16, weight: "heavy" }, null)[0].w;
ok(heavy > thin * 2 && Math.abs(heavy - W / 16) < 0.01, "thickness: heavy bars fill their column, thin ones leave room", { thin, heavy });
const lineThin = VS.shapedPlan("scope", lv, W, H, {}, { weight: "thin" }, null)[0].width, lineHeavy = VS.shapedPlan("scope", lv, W, H, {}, { weight: "heavy" }, null)[0].width;
ok(lineHeavy > lineThin * 4, "thickness: lines get heavier", { lineThin, lineHeavy });

const peaks = Array.from({ length: 16 }, () => 0.9);
const withCaps = VS.shapedPlan("bars", lv, W, H, {}, { count: 16, caps: true }, peaks);
ok(withCaps.filter(o => o.paint && o.paint.role === "accent").length === 16, "caps on: one peak cap per bar");
ok(VS.shapedPlan("bars", lv, W, H, {}, { count: 16, caps: false }, peaks).every(o => !(o.paint && o.paint.role === "accent")), "caps off: none");
ok(VS.capsOn("led", {}) && !VS.capsOn("led", { caps: false }) && !VS.capsOn("waves", { caps: true }), "LED keeps its caps by default; caps can be turned off; line styles have none");
ok(VS.shapedPlan("mirror", lv, W, H, {}, { count: 16, caps: true }, peaks).filter(o => o.paint && o.paint.role === "accent").length === 32, "mirror: caps both ways");

// lean / bend keep every style inside the box
let worst = 0;
for (const st of STYLES) for (const lean of [-60, -30, 0, 30, 60]) for (const bend of [-180, -90, -30, 0, 30, 90, 180]) for (const weight of ["thin", "heavy"]) {
    const sh = { lean, bend, weight, count: 24, caps: true };
    const pk = VS.stepPeaks(st, lv, [], W, sh);
    const b = box(VS.bendPlan(VS.shapedPlan(st, lv, W, H, { t: 1, layers: 3, samples: 80 }, sh, pk), W, H, sh));
    const over = Math.max(-b.x0, -b.y0, b.x1 - W, b.y1 - H, 0);
    const allow = 1.5;
    worst = Math.max(worst, over);
    if (over > allow) { failed++; console.log("FAIL inside the box", st, lean, bend, weight, JSON.stringify(b)); }
}
ok(true, "lean × bend × thickness × 8 styles stay inside the box (worst overflow " + worst.toFixed(2) + " px)");

// direction: lean +30 moves a bar's tip right of its base; arch lifts the middle, bowl the ends
const leanRight = VS.shapeMap(W, H, { lean: 30 }), baseX = leanRight(100, H)[0], tipX = leanRight(100, 0)[0];
ok(tipX > baseX + 30, "lean +30: tips go right", { baseX, tipX });
const leanLeft = VS.shapeMap(W, H, { lean: -30 });
ok(leanLeft(100, 0)[0] < leanLeft(100, H)[0] - 30, "lean -30: tips go left");
const arch = VS.shapeMap(W, H, { bend: 90 }), bowl = VS.shapeMap(W, H, { bend: -90 });
ok(arch(W / 2, H)[1] < arch(0, H)[1] - 5, "arch: the middle of the base rides higher than its ends");
ok(bowl(0, H)[1] < bowl(W / 2, H)[1] - 5, "bowl: the ends ride higher than the middle");
ok(arch(0, 0)[0] < arch(0, H)[0] && arch(W, 0)[0] > arch(W, H)[0], "arch: end columns fan outwards");
ok(bowl(0, 0)[0] > bowl(0, H)[0] && bowl(W, 0)[0] < bowl(W, H)[0], "bowl: end columns lean in");
const flat = VS.shapeMap(W, H, {});
ok(flat(37, 12)[0] === 37 && flat(37, 12)[1] === 12, "no lean / bend: the identity");

// continuous thickness: names map onto 0..1, widths grow with t, t = 1/3 (and unset) is the plain look
ok(VS.weightT("thin") === 0 && VS.weightT("heavy") === 1 && Math.abs(VS.weightT("regular") - 1 / 3) < 1e-9 && Math.abs(VS.weightT(undefined) - 1 / 3) < 1e-9, "thickness names map onto 0..1");
ok(VS.isPlain({ weight: 0.333 }) && !VS.isPlain({ weight: 0.5 }), "thickness 33 % is the style's own look");
{
    let prev = -1, prevLine = -1, mono = true;
    for (let t = 0; t <= 1.0001; t += 0.05) {
        const bw = VS.shapedPlan("bars", lv, W, H, {}, { count: 16, weight: t }, null)[0].w;
        const lw = VS.shapedPlan("scope", lv, W, H, {}, { weight: t }, null)[0].width;
        if (Math.abs(t - 1 / 3) > 0.01 && (bw < prev - 1e-6 || lw < prevLine - 1e-6)) mono = false;
        if (Math.abs(t - 1 / 3) > 0.01) { prev = bw; prevLine = lw; }
    }
    ok(mono, "bar width and line width grow with thickness 0 → 100 %");
}

// the slider fields (services/widgets/VisShapeFields.js): read / store / text round-trip
{
    const vm = await import("node:vm"), fs = await import("node:fs");
    const src = fs.readFileSync(new URL("../services/widgets/VisShapeFields.js", import.meta.url), "utf8").replace(/^\.pragma library\s*/, "");
    const F = {}; vm.runInNewContext(src + "\n;Object.assign(out, { read, store, text, isSet, FIELDS, supports, supportsAny, capsDefault })", { out: F });
    ok(F.supports("bars", "visCaps") && !F.supports("scope", "visCount") && F.supports("horizon", "visBend") && !F.supports("radial", "visBend")
       && !F.supportsAny("liquid") && F.supports(undefined, "visLean") && F.capsDefault(undefined) && !F.capsDefault("radial"), "which rows each layout uses");
    ok(F.store("visCount", 0) === null && F.store("visCount", 2) === null && F.store("visCount", 48) === 48, "bars: 0 → AUTO (null), 48 kept");
    ok(F.store("visWeight", 0.33) === null && F.store("visWeight", 0.8) === 0.8 && F.read("visWeight", "heavy") === 1 && F.read("visWeight", undefined) === F.FIELDS.visWeight.def, "thickness: 33 % is the default, names read");
    ok(F.store("visLean", 0.3) === null && F.store("visLean", -24) === -24 && F.read("visLean", 999) === 60, "lean: 0 → null, clamps");
    ok(F.text("visBend", 45) === "∩ 45°" && F.text("visBend", -90) === "∪ 90°" && F.text("visBend", 0) === "FLAT" && F.text("visCount", 0) === "AUTO", "badge text");
    ok(!F.isSet("visBend", null) && F.isSet("visBend", 30), "isSet");
}

// the per-column form bendPlan uses for narrow rects equals the point map (m.col(x) + direction × (h - y))
{
    let worst = 0;
    for (const sh of [{ lean: 30 }, { lean: -50 }, { bend: 120 }, { bend: -90, lean: 20 }, { bend: 180, lean: -60 }]) {
        const m = VS.shapeMap(W, H, sh);
        for (let x = 0; x <= W; x += 7) for (let y = 0; y <= H; y += 13) {
            const p = m(x, y), c = m.col(x), d = H - y;
            worst = Math.max(worst, Math.hypot(p[0] - c[0] - c[2] * d, p[1] - c[1] - c[3] * d));
        }
    }
    ok(worst < 1e-6, "column form = point form (worst " + worst.toExponential(1) + " px)");
}

// strands: the kept tables give the plain formula's points, and the flat form the painter takes is the same line
{
    const plain = (l, w, h, n, t) => Array.from({ length: n }, (_, s) => Array.from({ length: Math.round(w / 3) + 1 }, (_, k) => {
        const u = k / Math.round(w / 3), amp = (0.4 + 0.6 * CV.sample(l, k, Math.round(w / 3) + 1)) * (h / 2 - 1) * Math.sin(Math.PI * u);
        return [u * w, h / 2 + amp * Math.sin(s * 1.9 + t * (1.2 + s * 0.17) + u * Math.PI * 2 * (2 + (s % 3) * 0.6)) * (1 - s / (n * 1.4))];
    }));
    let worst = 0;
    for (const [w, h, t] of [[224, 16, 0], [60, 14, 9.7], [600, 90, 4000], [224, 16, 55]]) {
        const a = plain(lv, w, h, 7, t), b = CV.strands(lv, w, h, 7, t), f = VP.visPlan("strands", lv, w, h, { t, flat: true });
        a.forEach((line, s) => line.forEach((p, k) => {
            worst = Math.max(worst, Math.abs(p[0] - b[s][k][0]), Math.abs(p[1] - b[s][k][1]), Math.abs(p[0] - f[s].xs[k]), Math.abs(p[1] - f[s].ys[k]));
        }));
    }
    ok(worst < 1e-6, "strands = the plain formula, as points and flat (worst " + worst.toExponential(1) + " px)");
    const log = [], g = { beginPath() {}, stroke() {}, moveTo(x, y) { log.push(x, y) }, lineTo(x, y) { log.push(x, y) } };
    VP.paintOps(g, VP.visPlan("strands", lv, 224, 16, { t: 3 }), ["#fff"], {});
    const points = log.splice(0).join();
    VP.paintOps(g, VP.visPlan("strands", lv, 224, 16, { t: 3, flat: true }), ["#fff"], {});
    ok(points === log.join() && points.length > 0, "the painter draws both forms alike");
}

console.log(failed ? "vis-shape-check: " + failed + " FAILED" : "vis-shape-check: all passed");
process.exit(failed ? 1 : 0);
