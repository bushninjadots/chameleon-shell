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
    + "\n;Object.assign(C, { luminance, ratio, blend, floorColor, floorAlpha })", { C, Math, Infinity })
const hex = h => ({ r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255 })
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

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
    assert.match(themeSrc, /_nominal:[^\n]*contrastFloor\(/, "Theme floors nominal via contrastFloor")
    assert.match(themeSrc, /_warning:[^\n]*contrastFloor\(/, "Theme floors warning via contrastFloor")
})

console.log(passed + " checks passed")
