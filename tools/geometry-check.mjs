#!/usr/bin/env node
// geometry-check — sanity cases for components/Geometry.js cutoutPath (CHAM-25).
// Run: node tools/geometry-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = readFileSync(fileURLToPath(new URL("../components/Geometry.js", import.meta.url)), "utf8")
const G = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(G, { path, cutoutPath, cutoutBase, bezelCorner, stepWidth, sameCut })", { G, Math, Object, Number })
const ticksSrc = readFileSync(fileURLToPath(new URL("../components/RulerTicks.js", import.meta.url)), "utf8")
vm.runInNewContext(ticksSrc.replace(/^\.pragma library\s*$/m, "") + "\n;Object.assign(G, { stripTicks })", { G, Math, Object, Number })

// Parse M/L/Q/Z into a polygon; each Q is flattened to 4 segments.
function poly(d) {
    const t = d.trim().split(/\s+/), pts = []
    let i = 0, cur = null
    const num = () => Number(t[i++])
    while (i < t.length) {
        const c = t[i++]
        if (c === "M" || c === "L") { cur = { x: num(), y: num() }; pts.push(cur) }
        else if (c === "Q") {
            const cx = num(), cy = num(), x = num(), y = num(), p0 = cur
            for (let k = 1; k <= 4; k++) {
                const s = k / 4, u = 1 - s
                pts.push({ x: u * u * p0.x + 2 * u * s * cx + s * s * x, y: u * u * p0.y + 2 * u * s * cy + s * s * y })
            }
            cur = { x, y }
        } else if (c === "Z") break
        else throw new Error("bad token " + c)
    }
    return pts.filter((p, j) => { const q = pts[(j + pts.length - 1) % pts.length]; return Math.hypot(p.x - q.x, p.y - q.y) > 1e-6 })
}
const area = P => P.reduce((s, p, i) => { const q = P[(i + 1) % P.length]; return s + (p.x * q.y - q.x * p.y) }, 0) / 2
function segX(a, b, c, d) {
    const o = (p, q, r) => (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
    const o1 = o(a, b, c), o2 = o(a, b, d), o3 = o(c, d, a), o4 = o(c, d, b)
    return ((o1 > 1e-9 && o2 < -1e-9) || (o1 < -1e-9 && o2 > 1e-9)) && ((o3 > 1e-9 && o4 < -1e-9) || (o3 < -1e-9 && o4 > 1e-9))
}
function simple(P) {
    const n = P.length
    for (let i = 0; i < n; i++) for (let j = i + 2; j < n; j++) {
        if (i === 0 && j === n - 1) continue
        if (segX(P[i], P[(i + 1) % n], P[j], P[(j + 1) % n])) return false
    }
    return true
}
function inside(P, p) {
    let c = false
    for (let i = 0, j = P.length - 1; i < P.length; j = i++)
        if ((P[i].y > p.y) !== (P[j].y > p.y) && p.x < (P[j].x - P[i].x) * (p.y - P[i].y) / (P[j].y - P[i].y) + P[i].x) c = !c
    return c
}

const W = [8, 30, 1912, 1058], bar = { barX: 10, barW: 1900 }
const topN = [{ edge: "bottom", pos: 0.5, width: 200, depth: 12, slope: 12, radius: 0 }]
let fails = 0
function check(name, box, opts, extra) {
    const errs = []
    const [x0, y0, x1, y1] = box
    const grows = (opts.grows || [0, 0.5, 2.5, 3.5])
    const polys = {}
    for (const g of grows) {
        const d = G.cutoutPath(x0, y0, x1, y1, Object.assign({}, opts, { grow: g }))
        if (opts.expectEmpty) { if (d !== "") errs.push("expected empty path"); continue }
        if (!/^M /.test(d) || !/ Z$/.test(d)) { errs.push(`g${g}: not a closed path`); continue }
        if (/NaN|Infinity/.test(d)) { errs.push(`g${g}: NaN/Infinity`); continue }
        const P = poly(d)
        polys[g] = P
        if (P.length < 4) errs.push(`g${g}: < 4 vertices`)
        if (!simple(P)) errs.push(`g${g}: self-intersects`)
        const A = area(P)
        if (!(A > 0)) errs.push(`g${g}: area ${A.toFixed(1)} not clockwise/positive`)
        if (A > (x1 - x0 + 2 * g) * (y1 - y0 + 2 * g) + 0.01) errs.push(`g${g}: area exceeds box`)
        if (P.some(p => p.x < x0 - g - 0.01 || p.x > x1 + g + 0.01 || p.y < y0 - g - 0.01 || p.y > y1 + g + 0.01)) errs.push(`g${g}: vertex outside box`)
    }
    if (polys[0] && polys[3.5]) {
        const out = polys[0].filter(p => !inside(polys[3.5], p))
        if (out.length) errs.push(`grow 0 not contained in grow 3.5 (${out.length} pts)`)
    }
    if (extra && polys[0]) { const e = extra(polys[0], G.cutoutBase(x0, y0, x1, y1, opts)); if (e) errs.push(e) }
    fails += errs.length ? 1 : 0
    console.log((errs.length ? "FAIL " : "ok   ") + name + (errs.length ? "\n       " + errs.join("\n       ") : ""))
}
// every bay vertex (off the straight rim lines) stays clear of the corner reach
const reachOk = reach => (P, base) => {
    const [x0, , x1] = W
    const bad = base.filter(p => (p.x > x0 + 0.01 && p.x < x0 + reach - 0.01) || (p.x < x1 - 0.01 && p.x > x1 - reach + 0.01))
        .filter(p => p.y > W[1] + reach + 0.01 && p.y < W[3] - reach - 0.01)
    return bad.length ? `bay vertices inside corner reach: ${bad.length}` : null
}
const bays = base => base.filter(p => p.y > W[1] + 0.01 && p.y < W[3] - 0.01 && p.x > W[0] + 30 && p.x < W[2] - 30).length / 2

check("01 live: cut 17 + radius 25 + top bay", W, Object.assign({ chamfer: 17, radius: 25, topNotches: topN }, bar),
      (P, b) => (G.bezelCorner({ innerChamfer: 17, innerRadius: 25 }, 1904, 1028).style !== "cut" ? "precedence: chamfer must win" : null) || (bays(b) !== 1 ? `expected 1 bay, got ${bays(b)}` : null))
check("02 round 25, sharp shoulders", W, Object.assign({ radius: 25, topNotches: topN }, bar),
      (P, b) => b.filter(p => p.r > 0).length !== 4 ? "expected exactly 4 filleted corners" : null)
check("03 cut 8, nested grows 0.5/2.5/3.5", W, Object.assign({ chamfer: 8, topNotches: topN, bottomNotches: [{ edge: "top", pos: 0.5, width: 260, depth: 12, slope: 12 }] }, bar),
      (P, b) => bays(b) !== 2 ? "authored edge 'top' bottom bay dropped" : null)
check("04 tiny box 60, cut 28 → clamped", [0, 0, 60, 60], { chamfer: 28 },
      () => G.bezelCorner({ innerChamfer: 28 }, 60, 60).chamfer !== 12 ? "chamfer not clamped to 12" : null)
check("05 box 21, radius 28", [0, 0, 21, 21], { radius: 28, grows: [0, 0.5] })
check("06 box 20 → empty", [0, 0, 20, 20], { chamfer: 8, expectEmpty: true })
check("07 bay at pos 0.01 vs cut 17", W, Object.assign({ chamfer: 17, topNotches: [{ pos: 0.01, width: 200, depth: 12, slope: 12 }] }, bar), reachOk(17))
check("08 bay width 4000", W, Object.assign({ chamfer: 17, topNotches: [{ pos: 0.5, width: 4000, depth: 12, slope: 12 }] }, bar), reachOk(17))
check("09 two bays 10px apart → merged", W, Object.assign({ chamfer: 8, topNotches: [{ pos: 800, width: 100, depth: 12, slope: 12 }, { pos: 910, width: 100, depth: 12, slope: 12 }] }, bar),
      (P, b) => bays(b) !== 1 ? `expected 1 merged bay, got ${bays(b)}` : null)
check("10 slope 0 rectangular bay, grow 3.5", W, Object.assign({ chamfer: 8, topNotches: [{ pos: 0.5, width: 200, depth: 12, slope: 0 }] }, bar))
check("11 deep bays top+bottom in short box", [0, 0, 400, 80], { chamfer: 4, barX: 0, barW: 400,
      topNotches: [{ pos: 0.5, width: 200, depth: 60, slope: 10 }], bottomNotches: [{ edge: "bottom", pos: 0.5, width: 200, depth: 60, slope: 10 }] },
      (P, b) => { const ys = b.map(p => p.y); const top = Math.max(...ys.filter(y => y < 40)), bot = Math.min(...ys.filter(y => y > 40)); return bot - top < 20 ? "bays meet" : null })
check("12 shallow wide slope (40 over 8)", W, Object.assign({ chamfer: 8, topNotches: [{ pos: 0.5, width: 240, depth: 8, slope: 40 }] }, bar),
      () => {
          // the 3.5 bevel's slope must stay parallel to the grow-0 slope
          const p0 = poly(G.cutoutPath(...W, Object.assign({ chamfer: 8, topNotches: [{ pos: 0.5, width: 240, depth: 8, slope: 40 }] }, bar)))
          const p1 = poly(G.cutoutPath(...W, Object.assign({ chamfer: 8, grow: 3.5, topNotches: [{ pos: 0.5, width: 240, depth: 8, slope: 40 }] }, bar)))
          const sl = P => { const i = P.findIndex((p, k) => k > 0 && p.y > P[k - 1].y + 1 && p.x > 500); const a = P[i - 1], b = P[i]; return (b.y - a.y) / (b.x - a.x) }
          return Math.abs(sl(p0) - sl(p1)) > 1e-6 ? `bevel slope ${sl(p1).toFixed(4)} ≠ rim slope ${sl(p0).toFixed(4)}` : null
      })

// ── FR-07: the live notch list feeds the plate, so an extending bay deepens the cut ──
{
    const opts = depth => Object.assign({ chamfer: 8, barX: 10, barW: 1900,
        topNotches: [{ edge: "bottom", pos: 0.5, width: 160, depth, slope: 14 }] })
    const lowY = d => Math.max(...G.cutoutBase(...W, opts(d)).filter(p => p.x > 850 && p.x < 1070).map(p => p.y))
    const a = lowY(12), b = lowY(36), c = lowY(14)
    const good = b > a + 20 && b > c + 18
    fails += good ? 0 : 1
    console.log((good ? "ok   " : "FAIL ") + "12b live bay depth 12→36 deepens the plate cut" +
        (good ? "" : ` (y ${a} → ${b}, expected +24)`))
}

// ── CHAM-27 frame tabs: absolute bays, never merged with each other ──
const B = { Geometry: G }
vm.runInNewContext(readFileSync(fileURLToPath(new URL("../modules/bar/BarGeometry.js", import.meta.url)), "utf8")
    .replace(/^\.pragma library\s*$/m, "").replace(/^\.import .*$/m, "") +
    "\n;Object.assign(B, { frameMode, islandAttach, tabRestDepth, tabReach, tabBay, metrics, resolveAttach, centerX, surfaceNote })", { B, Geometry: G, Math, Object, Number })
const tabs3 = [B.tabBay(40, 200, 30, "chamfer"), B.tabBay(208, 400, 30, "round"), B.tabBay(408, 600, 30, "square")]
check("13 three tabs 8px apart stay three bays", W, Object.assign({ chamfer: 17, topTabs: tabs3 }, bar),
      (P, b) => bays(b) !== 3 ? `expected 3 separate tab bays, got ${bays(b)}` : null)
check("14 tab shapes round/square/chamfer at grow 3.5", W, Object.assign({ chamfer: 8, topTabs: tabs3, bottomTabs: [B.tabBay(800, 1100, 22, "round")] }, bar))
check("15 tab overlapping a notch is dropped", W, Object.assign({ chamfer: 8, topNotches: topN, topTabs: [B.tabBay(900, 1020, 30, "chamfer")] }, bar),
      (P, b) => bays(b) !== 1 ? `expected the notch only, got ${bays(b)} bays` : null)
check("16 deep tabs top + bottom in a short box never meet", [0, 0, 400, 80], { chamfer: 4, barX: 0, barW: 400,
      topTabs: [B.tabBay(60, 340, 60, "round")], bottomTabs: [B.tabBay(60, 340, 60, "chamfer")] },
      (P, b) => { const ys = b.map(p => p.y); const top = Math.max(...ys.filter(y => y < 40)), bot = Math.min(...ys.filter(y => y > 40)); return bot - top < 20 ? "tabs meet" : null })
// FR-08: the strip reports each tab 6px past its island; at the default 8px island gap neighbours overlap by 4px,
// which crossed their shoulders (self-intersection → a hole in the OddEvenFill plate)
const touching = [B.tabBay(40, 306, 30, "chamfer"), B.tabBay(302, 560, 30, "chamfer")]
check("18 tabs overlapping by 4px stay two clean bays", W, Object.assign({ chamfer: 17, topTabs: touching }, bar),
      (P, b) => bays(b) !== 2 ? `expected 2 bays, got ${bays(b)}` : null)
check("19 round tabs overlapping by 4px", W, Object.assign({ chamfer: 17, topTabs: [B.tabBay(40, 306, 30, "round"), B.tabBay(302, 560, 30, "round")] }, bar),
      (P, b) => bays(b) !== 2 ? `expected 2 bays, got ${bays(b)}` : null)
// FR-11: the stepped border's centre recess stays a detail, not half the screen
{
    const sw = [G.stepWidth(1900), G.stepWidth(400), G.stepWidth(80)]
    const bad = sw[0] > 160 || sw[1] !== Math.min(160, Math.max(36, 400 * 0.28)) || sw[2] < 0
    fails += bad ? 1 : 0
    console.log((bad ? "FAIL " : "ok   ") + "20 stepped recess capped at 160px on wide bars" + (bad ? "  got " + sw : ""))
}
{
    const errs = []
    const eq = (got, want, what) => { if (got !== want) errs.push(`${what}: got ${got}, want ${want}`) }
    eq(B.frameMode({}, 0, "top"), "none", "no bezel")
    eq(B.frameMode({ mergeBarsWithBezel: true }, 10, "top"), "fused", "legacy merge true")
    eq(B.frameMode({ mergeBarsWithBezel: false }, 10, "top"), "floating", "legacy merge false")
    eq(B.frameMode({ mergeBarsWithBezel: false, frameModes: { top: "tabs" } }, 10, "top"), "tabs", "explicit mode wins")
    eq(B.frameMode({ frameModes: { top: "bogus" } }, 10, "top"), "fused", "invalid mode falls back")
    eq(B.islandAttach("tabs", {}), "tab", "tabs inherit")
    eq(B.islandAttach("tabs", { frameAttach: "float" }), "float", "tabs → float")
    eq(B.islandAttach("tabs", { frameAttach: "fused" }), "tab", "fused only exists in a fused bar")
    eq(B.islandAttach("floating", { frameAttach: "tab" }), "tab", "floating → tab")
    eq(B.islandAttach("fused", {}), "fused", "fused inherit")
    eq(B.islandAttach("fused", { frameAttach: "float" }), "float", "fused → float keeps a chassis")
    const top = { height: 30, right: ["net"] }
    eq(B.tabRestDepth(top, "top", "tabs", {}, {}), 30, "tab depth defaults to bar height")
    eq(B.tabRestDepth(top, "top", "tabs", { tabDepth: 40 }, {}), 40, "global tab depth")
    eq(B.tabRestDepth(top, "top", "floating", {}, { "top.right.net": { split: true, frameAttach: "tab", tabDepth: 46 } }), 46, "floating bar with one deep tab")
    eq(B.tabRestDepth(top, "top", "fused", {}, { "bottom.left.x": { frameAttach: "tab" } }), 0, "other bar's override ignored")
    const tab = { split: true, frameAttach: "tab", tabDepth: 40, tabExtend: "hover", tabExtendTo: 62 }
    eq(B.tabReach(top, "top", "floating", {}, { "top.right.net": tab }), 62, "visible tab extends")
    eq(B.tabRestDepth(top, "top", "floating", {}, { "top.right.net": { ...tab, split: false } }), 0, "grouped override reserves nothing")
    eq(B.tabRestDepth(top, "top", "floating", {}, { "top.right.stashed": tab }), 0, "stashed override reserves nothing")
    eq(B.tabRestDepth({ ...top, shape: "notch" }, "top", "floating", {}, { "top.right.net": tab }), 0, "one-piece bar has no island tabs")
    eq(B.tabRestDepth({ ...top, mode: "ruler" }, "bottom", "tabs", {}, {}), 0, "ruler reserves no tabs")
    eq(B.tabRestDepth({ ...top, enabled: false }, "top", "tabs", {}, {}), 0, "hidden bar reserves no tabs")
    eq(B.resolveAttach(top, "top", "tabs", { attach: "floating", frameAttach: "float" }, {}).effective, "float", "old split override still works")
    eq(B.resolveAttach(top, "top", "tabs", { split: true, frameAttach: "fused" }, {}).reason, "Fused placement requires a fused bar.", "fallback explained")
    // FR-09: in-frame islands use the bezel surface; the inspector says so instead of silently ignoring overrides
    eq(B.surfaceNote({ own: true, effective: "tab" }, { fill: "glass" }), "Tab islands use the bezel surface; fill, border and opacity overrides apply to floating islands.", "tab island with an override explains")
    eq(B.surfaceNote({ own: true, effective: "fused" }, { border: "brackets" }).length > 0, true, "fused island with an override explains")
    eq(B.surfaceNote({ own: true, effective: "float" }, { fill: "glass" }), "", "floating island: overrides apply, no note")
    eq(B.surfaceNote({ own: true, effective: "tab" }, {}), "", "no override, no note")
    eq(B.centerX(1000, 100, 200, 800, 8), 450, "center stays fixed when clear")
    eq(B.centerX(1000, 100, 480, 800, 8), 488, "center clears a crowded left group")
    fails += errs.length ? 1 : 0
    console.log((errs.length ? "FAIL " : "ok   ") + "17 frame modes: legacy migration, island attach, resting depth" + (errs.length ? "\n       " + errs.join("\n       ") : ""))
}

// sameCut: an unchanged cut must not be written again (each write redraws the whole bar)
{
    const c = { x1: 1, x2: 2, fillTop: 3, edgeTop: 4, ix1: 5, ix2: 6, lineTop: 7 }
    const good = G.sameCut(c, Object.assign({}, c)) && G.sameCut(null, null) && !G.sameCut(c, null)
        && Object.keys(c).every(k => !G.sameCut(c, Object.assign({}, c, { [k]: 99 })))
    if (!good) { fails++; console.log("FAIL sameCut") } else console.log("ok   sameCut: equal, missing and each changed field")
}

// the ends of a pill are half circles, an ordinary round corner keeps its soft one
{
    const pill = G.path(100, 34, { radius: 999, notches: [] }), box = G.path(100, 34, { radius: 8, notches: [] })
    const n = pill.match(/-?[\d.]+/g).map(Number)      // M x y, then C c1 c2 end: the first end's middle must lie on the circle round (17, 17)
    const mid = i => (n[i] + 3 * n[i + 2] + 3 * n[i + 4] + n[i + 6]) / 8
    const off = Math.abs(Math.hypot(mid(0) - 17, mid(1) - 17) - 17)
    if (/Q/.test(pill) || off > 0.1 || /C/.test(box)) { fails++; console.log("FAIL pill ends are half circles (off by " + off + ")") }
    else console.log("ok   pill ends are half circles")
}

// helpers produce well-formed paths
const helpers = [G.stripTicks(40, 1880, 1, 24, 4, 2, 4, [[100, 300]])]
if (helpers.some(d => !d || /NaN|undefined|Infinity/.test(d))) { fails++; console.log("FAIL helper paths malformed") }
else console.log("ok   helpers (stripTicks)")

console.log(fails ? `\n${fails} failing` : "\nall cases pass")
process.exit(fails ? 1 : 0)
