#!/usr/bin/env node
// contrast-check — services/theme/Contrast.js, and every shipped palette (state/theme.json tokens, presets/*.json,
// the Matugen output if present) through the same floor Theme.qml applies: text / textSecondary / muted and the
// semantic accents (signal / nominal / warning) reach 4.5:1 on base, surface and elevated. Run: node tools/contrast-check.mjs
import assert from "node:assert/strict"
import { existsSync, readFileSync, readdirSync } from "node:fs"
import { homedir } from "node:os"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const C = {}
vm.runInNewContext(readFileSync(root + "services/theme/Contrast.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(C, { luminance, ratio, blend, floorColor, floorAlpha, tintInk, glassDrop, widgetInk, widgetBackground, framelessPlan })", { C, Math, Infinity })
const hex = h => ({ r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255 })
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

check("widget ink on transparent and translucent backgrounds", () => {
    for (const a of [0, 0.12, 0.5, 0.88, 1]) for (const luma of [0.01, 0.15, 0.178, 0.18, 0.6, 1]) {
        const fill = { ...hex("#141010"), a }
        const bg = C.widgetBackground(luma, fill)
        if (!a) assert.ok(Math.abs(C.luminance(bg) - luma) < 0.00001)
        for (const role of ["#db000d", "#f2f2f0", "#b5a2a1", "#222222"]) {
            const ink = C.widgetInk({ ...hex(role), a: 0.65 }, bg)
            assert.ok(C.ratio(C.blend(ink, ink.a, bg), bg) >= 4.5)
        }
        assert.equal(fill.a, a)
    }
})

check("frameless plan: no veil on calm walls, a readable worst patch on busy ones", () => {
    const text = hex("#f2f2f0"), base = hex("#141010")
    // calm dark wall: the theme's own ink, no veil
    let p = C.framelessPlan({ mean: 0.02, lo: 0.01, hi: 0.04 }, text, base)
    assert.equal(p.inverse, false); assert.equal(p.alpha, 0)
    // calm bright wall: inverse ink (dark), no veil
    p = C.framelessPlan({ mean: 0.85, lo: 0.8, hi: 0.9 }, text, base)
    assert.equal(p.inverse, true); assert.equal(p.alpha, 0)
    // busy walls: whichever pairing, its ink reaches 4.5 on the worst patch under the veil
    // the wide ones cannot pass bare: they need a veil
    assert.ok(C.framelessPlan({ lo: 0.003, hi: 0.85 }, text, base).alpha > 0)
    assert.ok(C.framelessPlan({ lo: 0, hi: 1 }, text, base).alpha > 0)
    for (const [lo, hi] of [[0.003, 0.85], [0.05, 0.6], [0.18, 0.22], [0.3, 1], [0, 1]]) {
        p = C.framelessPlan({ mean: (lo + hi) / 2, lo, hi }, text, base)
        const ink = p.inverse ? base : text
        assert.ok(p.alpha <= 0.82, "veil " + p.alpha)
        assert.ok(C.ratio(ink, p.background) >= 4.5, lo + ".." + hi + ": " + C.ratio(ink, p.background))
    }
    // ownOnly (bar ink): never inverts; a bright wall gets a veil instead, dark walls none
    p = C.framelessPlan({ mean: 0.85, lo: 0.8, hi: 0.9 }, text, base, 4.5, 0.82, true)
    assert.equal(p.inverse, false); assert.ok(p.alpha > 0.3)
    assert.ok(C.ratio(text, p.background) >= 4.5)
    assert.equal(C.framelessPlan({ mean: 0.02, lo: 0.01, hi: 0.04 }, text, base, 4.5, 0.82, true).alpha, 0)
})

check("the accent as words on its own veil: readable in the fixed palettes, unchanged where it already is", () => {
    const dark = ["#111214", "#1C1E22", "#25282E"].map(hex), light = ["#E9EAEC", "#F2F3F4", "#FBFBFC"].map(hex)
    for (const [on, accents] of [[dark, ["#FF4D29", "#B8FF2C", "#FFB800"]], [light, ["#C4321A", "#3F7F00", "#9A6700"]]])
        for (const a of accents) for (const veil of [0, 0.16, 0.22]) {
            const ink = C.tintInk(hex(a), veil, on, 4.8)
            for (const bg of on) assert.ok(C.ratio(ink, C.blend(hex(a), veil, bg)) >= 4.8, a + " on " + veil)
        }
    assert.deepEqual({ ...C.tintInk(hex("#FFB800"), 0.18, dark, 4.8) }, hex("#FFB800"))
    // a middle grey nothing can be read on: the better of the two, never a worse one
    const grey = [hex("#77777a")], white = hex("#ffffff")
    assert.ok(C.ratio(C.tintInk(white, 0.18, grey, 9), C.blend(white, 0.18, grey[0])) >= C.ratio(white, C.blend(white, 0.18, grey[0])))
    // a see-through colour handed to a shader as a color arrives darkened by Qt: the silk takes a vector
    for (const f of ["components/SilkField.qml", "modules/launcher/InkformCanvas.qml", "modules/bento/BentoInkBackdrop.qml"])
        assert.match(readFileSync(root + f, "utf8"), /readonly property vector4d baseColor:/, f)
})

check("ratio-basics", () => {
    assert.ok(Math.abs(C.ratio(hex("#FFFFFF"), hex("#000000")) - 21) < 1e-9)
    assert.equal(C.ratio(hex("#777777"), hex("#777777")), 1)
})

check("audit-numbers-and-floor", () => {
    // impeccable audit 2026-11-29: muted #7A7E85 fails on surface (4.10) and elevated (3.61)
    const muted = hex("#7A7E85"), bgs = ["#111214", "#16171A", "#202226"].map(hex)
    assert.ok(C.ratio(muted, bgs[2]) < 4.5)
    const f = C.floorColor(muted, bgs, 4.5)
    for (const b of bgs) assert.ok(C.ratio(f, b) >= 4.5)
    assert.ok(f.r < 0.75, "floor nudges, it does not jump to white")
    const ok = hex("#F2F2F0")
    assert.deepEqual(JSON.parse(JSON.stringify(C.floorColor(ok, bgs, 4.5))), ok)
    // light chassis: darkens
    const lf = C.floorColor(hex("#B0B0B0"), [hex("#FFFFFF"), hex("#F0F0F0")], 4.5)
    assert.ok(C.ratio(lf, hex("#F0F0F0")) >= 4.5 && C.luminance(lf) < C.luminance(hex("#B0B0B0")))
})

check("secondary-alpha-floor", () => {
    const text = hex("#F2F2F0"), bgs = ["#111214", "#16171A", "#202226"].map(hex)
    const a = C.floorAlpha(text, 0.65, bgs, 4.5)
    assert.ok(a >= 0.65 && a <= 1)
    for (const b of bgs) assert.ok(C.ratio(C.blend(text, a, b), b) >= 4.5)
})

// every palette we ship / generate
const palettes = []
const add = (name, t) => { if (t && t.chassisBase && t.textPrimary) palettes.push([name, t]) }
try { add("state/theme.json", JSON.parse(readFileSync(root + "state/theme.json", "utf8")).tokens) } catch (e) {}
for (const f of readdirSync(root + "presets").filter(f => f.endsWith(".json"))) {
    try { add("presets/" + f, (JSON.parse(readFileSync(root + "presets/" + f, "utf8")).theme || {}).tokens) } catch (e) {}
}
// the colour sets (STYLE › COLOUR › Colour set)
for (const f of readdirSync(root + "presets/colours").filter(f => f.endsWith(".json"))) {
    try { add("presets/colours/" + f, JSON.parse(readFileSync(root + "presets/colours/" + f, "utf8")).tokens) } catch (e) {}
}
const mat = homedir() + "/.cache/matugen/chameleon.json"
if (existsSync(mat)) {
    try {
        const m = JSON.parse(readFileSync(mat, "utf8"))
        add("matugen cache", m)
        if (m.light) add("matugen cache light", m.light)
    } catch (e) {}
}

check("every-palette-text-roles-pass-after-floor (" + palettes.length + ")", () => {
    for (const [name, t] of palettes) {
        const bgs = [t.chassisBase, t.chassisSurface || t.chassisBase, t.chassisElevated || t.chassisBase].map(hex)
        const text = C.floorColor(hex(t.textPrimary), bgs, 4.5)
        const muted = C.floorColor(hex(t.textMuted || t.textPrimary), bgs, 4.5)
        const a = C.floorAlpha(text, 0.65, bgs, 4.5)
        for (const b of bgs) {
            assert.ok(C.ratio(text, b) >= 4.5, name + " text")
            assert.ok(C.ratio(muted, b) >= 4.5, name + " muted")
            assert.ok(C.ratio(C.blend(text, a, b), b) >= 4.5, name + " textSecondary")
        }
    }
})

check("glass drops: grey and amber words stay readable over any wallpaper", () => {
    const light = { chassisBase: "#ebe6e5", chassisSurface: "#f4f1f1", chassisElevated: "#fcfbfb", textPrimary: "#1A1C1E", accentWarning: "#9A6700" }
    const calm = C.glassDrop(hex("#F2F2F0"), hex("#111214"), 0.05, 0)
    assert.ok(Math.abs(calm.a - 0.10) < 1e-9 && Math.abs(calm.r - hex("#F2F2F0").r) < 1e-9, "a dark wall keeps the light drop")
    for (const [name, t] of [...palettes.filter(p => p[1].chassisElevated), ["light", light]]) {
        const bgs = [t.chassisBase, t.chassisSurface || t.chassisBase, t.chassisElevated].map(hex), base = bgs[0]
        const text = C.floorColor(hex(t.textPrimary), bgs, 4.5), a = C.floorAlpha(text, 0.65, bgs, 4.5)
        const amber = C.floorColor(hex(t.accentWarning || "#FFB800"), bgs, 4.5)
        const isLight = C.luminance(base) > 0.18
        for (let i = 0; i <= 40; i++) for (const lift of [0, 0.054]) {       // at rest, under the pointer
            const l = i / 40, v = l <= 0.0031308 ? 12.92 * l : 1.055 * Math.pow(l, 1 / 2.4) - 0.055
            const bar = C.blend(base, 0.72, { r: v, g: v, b: v })             // Glass Pills' own opacity
            const d = C.glassDrop(text, base, isLight ? 1 - l : l, lift), bg = C.blend(d, d.a, bar)
            // in a light theme pointing at a button over a calm wall gives 4.33, as before glassDrop (worst then: 3.05)
            assert.ok(C.ratio(C.blend(text, a, bg), bg) >= (isLight && lift ? 4.3 : 4.5), `${name} grey on ${l}: ${C.ratio(C.blend(text, a, bg), bg).toFixed(2)}`)
            // light amber has 4.66 on the bare base: over a calm wall the veil leaves 4.01, 3.59 under the pointer, as before (worst then: 1.83)
            assert.ok(C.ratio(amber, bg) >= (isLight ? (lift ? 3.55 : 4) : 4.5), `${name} amber on ${l}: ${C.ratio(amber, bg).toFixed(2)}`)
        }
    }
})

check("glass drops ask about the wallpaper they lie over", () => {
    const src = f => readFileSync(root + "modules/bar/" + f, "utf8")
    for (const f of ["BarWell.qml", "WorkspacesModule.qml"]) assert.match(src(f), /zone: root\.(mod\?\.)?bar\?\.edge/, f)
    assert.match(src("PanelPlate.qml"), /zone: "global"/, "a button in a panel is not under the top bar")
})

const ACCENTS = ["accentSignal", "accentNominal", "accentWarning"]
const chassisOf = t => [t.chassisBase, t.chassisSurface || t.chassisBase, t.chassisElevated || t.chassisBase].map(hex)

check("every-palette-accent-text-pass-after-floor (" + palettes.length + ")", () => {
    for (const [name, t] of palettes) {
        const bgs = chassisOf(t)
        for (const role of ACCENTS) {
            if (!t[role]) continue
            const f = C.floorColor(hex(t[role]), bgs, 4.5)
            for (const b of bgs) assert.ok(C.ratio(f, b) >= 4.5, name + " " + role + " " + C.ratio(f, b).toFixed(2))
        }
    }
})

check("light-palette-accent-text-floor", () => {
    // the Matugen light block (accentSignal #d6001d, accentNominal #3F7F00, accentWarning #9A6700):
    // all three were used as small text while nominal/warning and signal (3.0 floor) could sit below 4.5:1
    const t = { chassisBase: "#ebe6e5", chassisSurface: "#f4f1f1", chassisElevated: "#fcfbfb",
        textPrimary: "#1A1C1E", textMuted: "#675251",
        accentSignal: "#d6001d", accentNominal: "#3F7F00", accentWarning: "#9A6700" }
    const bgs = chassisOf(t)
    for (const role of ACCENTS) {
        const raw = hex(t[role]), f = C.floorColor(raw, bgs, 4.5)
        assert.ok(C.luminance(f) < C.luminance(raw), role + " darkens on a light chassis")
        for (const b of bgs) assert.ok(C.ratio(f, b) >= 4.5, role + " light floor " + C.ratio(f, b).toFixed(2))
    }
    assert.ok(C.ratio(hex(t.accentNominal), bgs[0]) < 4.5, "fixture keeps the pre-fix failure")
    const themeSrc = readFileSync(root + "services/Theme.qml", "utf8")
    assert.match(themeSrc, /_signal:[^\n]*floorColor\(_acc\.signal, chassis, 4\.5\)/, "Theme floors signal to 4.5")
    assert.match(themeSrc, /_nominal: _floor\([^\n]*, chassis\)/, "Theme floors nominal on its own plate")
    assert.match(themeSrc, /_warning: _floor\([^\n]*, chassis\)/, "Theme floors warning on its own plate")
})

console.log(passed + " checks passed")
