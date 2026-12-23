#!/usr/bin/env node
// notch-join-check — one rule for every popout that opens from a notched bar edge (BarPopoutMath.notchJoin* +
// NotchFit.withTick's reach): a mouth touching a notch hangs from that notch's floor, and the notch widens until the
// whole mouth sits on its floor. Swept over notch widths, depths, slopes, concave curves, positions, panel widths and
// places, top and bottom bars. Regression: islands under narrow / deep / folding notches left a notch-depth gap of
// wallpaper beside the slopes, and an off-centre notch poked into the side of a panel it did not belong to.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";

const root = fileURLToPath(new URL("..", import.meta.url));
const load = (p, names) => runInNewContext(readFileSync(join(root, p), "utf8").replace(/^\.pragma library\s*/m, "").replace(/^\.import .*$/mg, "")
    + "\n;({ " + names.join(", ") + " })", { Math, Number, isFinite, Infinity, Object, Array, CC: {} });
const M = load("modules/island/BarPopoutMath.js", ["notchJoin", "notchJoinFor", "notchReach", "notchRun", "growth", "grownSpan"]);
const NF = load("modules/bar/NotchFit.js", ["bay", "effectiveBay"]);
const G = load("components/Geometry.js", ["concaveRun"]);
let failed = 0, cases = 0;
const fail = (name, extra) => { failed++; if (failed <= 12) console.log("FAIL " + name + " :: " + JSON.stringify(extra)) };
const ok = (c, name, extra) => { if (c) console.log("PASS " + name); else fail(name, extra) };

const BX = 8, BW = 1904, LO = BX + 2, HI = BX + BW - 2;
// the drawn notch's depth fraction at x (bar frame), as Geometry draws it: slope ramps, or the concave curve's run
function drawn(n) {
    const b = NF.bay(n, BW), x0 = b.x0 + BX, x1 = b.x1 + BX
    const run = n.curve === "concave" ? G.concaveRun({ slope: b.slope, radius: b.radius, depth: b.depth, x0: x0, x1: x1 }) : b.slope
    return { x0: x0, x1: x1, run: run, w: b.width }
}
function depthAt(s, x) {
    if (x <= s.x0 || x >= s.x1 || s.w <= 0) return 0
    return s.run <= 0 ? 1 : Math.min(1, (x - s.x0) / s.run, (s.x1 - x) / s.run)
}
function grown(n, j, p) {
    const r = M.notchReach(j, LO, HI)
    const tick = r ? { reach: { p: p, x0: r.x0 - BX, x1: r.x1 - BX, boxW: BW, run: r.run } } : null
    return { r: r, n: NF.effectiveBay(n, 0, "static", 22, 140, 0, tick) }
}

const widths = [80, 140, 220, 260, 515, 900, 1300, 1700], depths = [8, 24, 40, 60, 96]
const slopes = [0, 0.1, 0.3, 0.45, 24], curves = [["", 0], ["concave", 0], ["concave", 8], ["concave", 30]]
const poss = [0.1, 0.32, 0.5, 0.7, 0.9], panels = [200, 368, 620, 850, 1300]
let joins = 0, clamped = 0, worst = 0
for (const w of widths) for (const d of depths) for (const s of slopes) for (const [curve, radius] of curves) for (const pos of poss) {
    const n = { edge: "bottom", pos: pos, width: w, depth: d, slope: s < 1 ? Math.round(s * w) : s, radius: radius, curve: curve }
    const ncx = BX + pos * BW
    for (const pw of panels) for (const at of [ncx, ncx - w / 2, ncx + w / 2, 300, 960, 1700]) {
        const m1 = Math.max(BX, at - pw / 2), m2 = Math.min(BX + BW, m1 + pw)
        cases++
        const j = M.notchJoin([n], BX, BW, m1, m2)
        const x0 = Math.max(BX, ncx - w / 2), x1 = Math.min(BX + BW, ncx + w / 2)
        if (!j) { if (Math.min(m2, x1) - Math.max(m1, x0) > 0) fail("a mouth over a notch joins it", { n, m1, m2 }); continue }
        joins++
        const g = grown(n, j, 1)
        // every x of the mouth sits on the full floor, except a wedge the bar's own end leaves no room for
        // gaps can only open near the mouth's ends (the grown notch's slopes sit just outside them): sample those densely
        const reach = j.reachRun + 12, xs = [(m1 + m2) / 2]
        for (let x = m1; x <= Math.min(m2, m1 + reach); x += 1) xs.push(x)
        for (let x = Math.max(m1, m2 - reach); x <= m2; x += 1) xs.push(x)
        const s = drawn(g.n)
        for (const x of xs) {
            const f = depthAt(s, x)
            if (f >= 0.999) continue
            // only the sliver of the mouth past the notch's reach limits (2 px inside the bar box)
            const nearEnd = x < LO + 0.5 || x > HI - 0.5
            if (nearEnd) { clamped++; continue }
            const gap = (1 - f) * d
            worst = Math.max(worst, gap)
            if (gap > 0.5) { fail("mouth on the floor", { n, m1, m2, x, gap, r: g.r, grown: g.n }); break }
        }
        // the notch only ever grows, and p scales it: closed = the saved shape, half-open in between
        const g0 = grown(n, j, 0).n, gh = grown(n, j, 0.5).n
        if (Math.abs(g0.width - w) > 0.01 || Math.abs(Number(g0.pos) - pos) > 1e-9) fail("p = 0 keeps the saved notch", { n, g0 })
        if (!(gh.width >= w - 0.01 && gh.width <= g.n.width + 0.01)) fail("p = 0.5 lies between", { n, gh: gh.width, full: g.n.width })
        if (g.n.width < w - 0.01) fail("never narrower", { n, grown: g.n })
    }
}
ok(failed === 0, "matrix: " + cases + " mouths, " + joins + " joined, every mouth on its notch's floor (worst gap " + worst.toFixed(2) + " px; " + clamped + " samples in the 2 px bar-end margin)")

// a panel already on the floor leaves the notch alone
const user = { edge: "bottom", pos: 0.5, width: 515, depth: 24, slope: 24, radius: 8, curve: "concave" }
const jj = M.notchJoin([user], BX, BW, 739, 1107)
ok(jj && M.notchReach(jj, LO, HI) === null, "a mouth inside the flat floor does not widen the notch", jj)
// the user's 820 px Bento under that notch: widened to hold the mouth on both sides
const jb = M.notchJoin([user], BX, BW, 536, 1384), rb = M.notchReach(jb, LO, HI)
ok(rb && rb.x0 <= 536 - 24 && rb.x1 >= 1384 + 24, "Bento's 848 px mouth widens the 515 px notch past both flares", rb)
// two notches: the one the mouth overlaps most hosts it
const two = [{ edge: "bottom", pos: 0.3, width: 300, depth: 24, slope: 24 }, { edge: "bottom", pos: 0.7, width: 300, depth: 24, slope: 24 }]
const j2 = M.notchJoin(two, BX, BW, 1200, 1500)
ok(j2 && j2.i === 1, "two notches: the mouth joins the one it overlaps most", j2)
ok(M.notchJoin(two, BX, BW, 760, 1160) === null, "a mouth between two notches hangs from the flat edge")
// T: the floor, top and bottom bars
const bar = { shape: "notch", chassis: { x: BX, width: BW }, motionNotchList: [user], inset: 8, attach: "flush", barH: 34, floatRimY: 0, height: 300 }
const jt = M.notchJoinFor(bar, 536, 1384)
ok(jt && jt.T === 58, "top bar: the panel's top edge is the notch floor (34 + 24)", jt && jt.T)
const jbot = M.notchJoinFor(Object.assign({}, bar, { isBottom: true }), 536, 1384)
ok(jbot && jbot.T === 300 - 58, "bottom bar: the edge mirrors (height - 58)", jbot && jbot.T)
ok(M.notchJoinFor(Object.assign({}, bar, { pillMode: true }), 536, 1384) === null, "pill bars have no notch to join")
ok(M.notchJoinFor(Object.assign({}, bar, { shape: "full" }), 536, 1384) === null, "non-notch bars hang from their edge")
// concave run: a 515 px concave notch with radius 30 needs that run beside the mouth, not the slope
const cc = { edge: "bottom", pos: 0.5, width: 515, depth: 24, slope: 10, radius: 30, curve: "concave" }
const jc = M.notchJoin([cc], BX, BW, 536, 1384)
ok(jc && jc.reachRun === 30 && M.notchReach(jc, LO, HI).x0 <= 536 - 30, "concave: the curve's run, not the slope, sets the reach", jc)

// opening: the notch and the panel grow together, never back, and end on the finished panel
for (const style of ["slide", "pop", "zoom", "fade"]) {
    let last = -1, good = M.growth(0, style) === 0 && Math.abs(M.growth(1, style) - 1) < 1e-9
    for (let i = 0; i <= 50; i++) { const v = M.growth(i / 50, style); if (v < last - 0.011 || v < 0 || v > 1) good = false; last = v }
    ok(good, "growth " + style + ": 0 to 1", [M.growth(0, style), M.growth(1, style)])
}
{
    let prev = null, good = true
    for (let i = 0; i <= 20; i++) {
        const s = M.grownSpan(jb, 536, 1384, 12, i / 20)
        if (s.x1 - s.x0 < 24 || s.x0 < 536 || s.x1 > 1384 || (prev && (s.x0 > prev.x0 || s.x1 < prev.x1))) good = false
        prev = s
    }
    ok(good && prev.x0 === 536 && prev.x1 === 1384, "a growing panel only widens, inside its finished width", prev)
    const none = M.grownSpan(null, 100, 400, 12, 0.2)
    ok(none.x0 === 100 && none.x1 === 400, "no notch: full width from the start", none)
}

console.log(failed ? "notch-join-check: " + failed + " FAILED" : "notch-join-check: all passed (" + cases + " cases)")
process.exit(failed ? 1 : 0)
