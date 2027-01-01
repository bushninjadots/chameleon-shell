#!/usr/bin/env node
// layout-edits-check — cases for services/state/LayoutEdits.js and PresetApply.js (ShellState's extracted helpers).
// Run: node tools/layout-edits-check.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const load = (rel, names, ctx) => {
    const src = readFileSync(fileURLToPath(new URL("../services/state/" + rel, import.meta.url)), "utf8")
        .replace(/^\.pragma library\s*$/m, "").replace(/^\.import .*$/gm, "")
    const out = {}
    vm.runInNewContext(src + "\n;Object.assign(out, { " + names + " })", Object.assign({ out, JSON, Object, Array }, ctx))
    return out
}
const H = load("StateHelpers.js", "clone, merge, mergePresetTheme, stripRetiredGeometry, findPinned, pinnedKey, carryPinned, carryGames, normalizeLayout, thinSeat, toggleExpanderChild, toggleNotchChild")
const LE = load("LayoutEdits.js", "patchModule, clearModule, splitAll, addExpander, isExpanderKey", { H })
const PA = load("PresetApply.js", "apply, unknownHyprKeys, HYPR_KEYS", { H })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b)

let L = { moduleOverrides: { "top.left.clock": { a: 1 } } }
LE.patchModule(L, "top.left.clock", { a: null, b: 2 })
check("patch sets and deletes keys", eq(L.moduleOverrides["top.left.clock"], { b: 2 }), L)
LE.patchModule(L, "top.left.clock", { b: undefined })
check("an emptied override is removed", L.moduleOverrides["top.left.clock"] === undefined, L)
check("clearing a missing override reports no change", LE.clearModule({}, "x") === false)

L = { bars: { top: { shape: "pill", left: ["clock"], right: ["net"] } } }
LE.splitAll(L, "top", true)
check("split turns a pill bar into islands and marks modules", L.bars.top.shape === "islands" && L.moduleOverrides["top.left.clock"].split === true, L)
LE.splitAll(L, "top", false)
check("unsplit removes the marks", Object.keys(L.moduleOverrides).length === 0, L)
check("split on a missing bar reports no change", LE.splitAll({ bars: {} }, "top", true) === false)

L = { bars: { top: { right: ["expander"] } } }
const ex = LE.addExpander(L, "top", "right")
check("a second expander gets a fresh key", ex.key === "expander_2" && L.bars.top.right.join() === "expander,expander_2", L)
check("expander override points left from the right section", L.moduleOverrides["top.right.expander_2"].direction === "left")
check("isExpanderKey", LE.isExpanderKey("expander_3") && !LE.isExpanderKey("clock"))

const cur = { geometry: { hyprBorder: { active: "signal" }, bezel: { lockAcrossPresets: true, width: 9 }, global: { opacity: 0.5 } },
              layout: { clockFormat: "HH:mm", bars: {} }, theme: { source: "matugen", tokens: { a: "#111111" } }, hud: {} }
const def = { geometry: { global: { opacity: 0.92, fill: "solid" }, bars: {} }, layout: { bars: {} }, theme: { source: "matugen", tokens: {} }, hud: { x: 1 } }
const out = PA.apply({ geometry: { global: { fill: "glass" } }, layout: { barStyle: "relay" } }, cur, def)
check("preset geometry merges over defaults, not the current values", out.geometry.global.opacity === 0.92 && out.geometry.global.fill === "glass", out.geometry)
check("hyprBorder and a locked bezel survive a preset", out.geometry.hyprBorder.active === "signal" && out.geometry.bezel.width === 9, out.geometry)
check("layout preferences survive a preset", out.layout.clockFormat === "HH:mm" && out.layout.barStyle === "relay", out.layout)
check("domains the preset does not name are untouched", out.theme === undefined && out.hud === undefined, Object.keys(out))
const swell = lock => PA.apply({ geometry: { frameMusic: { enabled: false } } }, { geometry: { bezel: { lockAcrossPresets: lock }, frameMusic: { enabled: true, depth: 90 } } }, def).geometry.frameMusic
check("keeping the frame across looks keeps it swelling with music", eq(swell(true), { enabled: true, depth: 90 }) && swell(false).enabled === false, swell(true))
const locked = PA.apply({ theme: { lockPalette: true, tokens: { a: "#ff0000" } } }, cur, def)
check("a locking preset saves the old palette in restore", locked.theme.source === "static" && locked.theme.restore.source === "matugen", locked.theme)
// window options (hypr.decoration) from looks: a value the user set wins
const hdef = { decoration: { gaps_in: 6, gaps_out: 12, rounding: 4 } }
const lookA = { layout: {}, hypr: { decoration: { gaps_in: 2, rounding: 0 } } }, lookB = { layout: {} }
let h = PA.apply(lookA, { hypr: { decoration: { gaps_in: 6, gaps_out: 20, rounding: 4 } } }, Object.assign({}, def, { hypr: hdef })).hypr
check("a look sets window options still at their default", h.decoration.gaps_in === 2 && h.decoration.rounding === 0, h)
check("the user's own gaps_out is kept", h.decoration.gaps_out === 20, h)
check("the look remembers what it set", eq(h.presetSet, { gaps_in: 2, rounding: 0 }), h.presetSet)
let h2 = PA.apply(lookB, { hypr: h }, Object.assign({}, def, { hypr: hdef })).hypr
check("the next look puts the previous look's values back to default", h2.decoration.gaps_in === 6 && h2.decoration.rounding === 4 && h2.presetSet === undefined, h2)
const userEdited = JSON.parse(JSON.stringify(h)); userEdited.decoration.gaps_in = 9
h2 = PA.apply(lookB, { hypr: userEdited }, Object.assign({}, def, { hypr: hdef })).hypr
check("a value the user changed after the look is kept", h2.decoration.gaps_in === 9 && h2.decoration.rounding === 4, h2)
check("a colour set alone does not touch window options", PA.apply({ theme: { tokens: {} } }, { hypr: h, theme: {} }, Object.assign({}, def, { hypr: hdef })).hypr === undefined)
check("only allowlisted window keys", eq(PA.unknownHyprKeys({ decoration: { gaps_in: 1, layout: "x" } }), ["layout"]))

import { readdirSync } from "node:fs"
for (const f of readdirSync(fileURLToPath(new URL("../presets", import.meta.url))).filter(n => n.endsWith(".json"))) {
    const p = JSON.parse(readFileSync(fileURLToPath(new URL("../presets/" + f, import.meta.url)), "utf8"))
    const bad = PA.unknownHyprKeys(p.hypr).concat(Object.keys(p.hypr || {}).filter(k => k !== "decoration"))
    const vals = Object.values((p.hypr || {}).decoration || {}).every(v => typeof v === "number" || typeof v === "boolean")
    check(f + ": window options allowlisted, numbers/booleans only", !bad.length && vals, bad)
}
// a bar with a thin edge has no room for a button there: it goes to the nearest part that hangs from it
{
    const C = {}
    vm.runInNewContext(readFileSync(fileURLToPath(new URL("../modules/bar/ModuleCatalog.js", import.meta.url)), "utf8").replace(/^\.(pragma|import).*$/gm, "") + "\n;Object.assign(C, { thinSeat, moveModuleAnywhere })", { C, qsTr: s => s })
    const look = n => JSON.parse(readFileSync(new URL("../presets/" + n + ".json", import.meta.url), "utf8")).layout
    for (const name of ["glass-pills", "rounded-islands", "notch", "classic-island", "floating-islands"])
        for (const sec of ["left", "center", "right"])
            check(name + " " + sec + ": loading and placing by hand agree", H.thinSeat(look(name).bars.top, sec) === C.thinSeat(look(name).bars.top, sec))
    const g = look("glass-pills"), was = g.bars.top.notches[2].width
    g.bars.top.right = ["stash"]; g.moduleOverrides = { "top.right.stash": { fill: "none" } }
    check("a button squashed into a thin edge moves to the nearest part", H.normalizeLayout(g) && !g.bars.top.right.length && g.bars.top.notches[2].modules.includes("stash")
        && g.bars.top.notches[2].width > was && !!g.moduleOverrides["top.notch2.stash"] && !g.moduleOverrides["top.right.stash"], g.bars.top)
    check("and stays there the next time", H.normalizeLayout(g) === false)
    const h = C.moveModuleAnywhere(look("glass-pills"), "stash", { kind: "bar", barId: "top", section: "right" }, 0)
    check("a button added by hand goes there too", h.bars.top.notches[2].modules.includes("stash") && !h.bars.top.right.length, h.bars.top)
    // whether the pinned apps stand on an island of their own is the look's choice; the rest of their style is the person's
    const full = n => JSON.parse(readFileSync(new URL("../presets/" + n + ".json", import.meta.url), "utf8")), wear = (n, l) => PA.apply(full(n), { layout: l, geometry: {} }, def).layout
    const pills = wear("pills", { bars: { top: { left: ["pinned"] } }, moduleOverrides: { "top.left.pinned": { iconSize: 20 } } }), next = wear("floating-islands", pills)
    check("Pills gives the pinned apps their own pill, and keeps their style", eq(pills.moduleOverrides["top.left.pinned"], { split: true, iconSize: 20 }), pills.moduleOverrides)
    check("the next look takes them back in", eq(next.moduleOverrides["top.left.pinned"], { iconSize: 20 }), next.moduleOverrides)
    const kept = PA.apply(full("pills"), { geometry: { bezel: { enabled: true, lockAcrossPresets: true, width: 9, frameModes: { top: "fused" } } }, layout: {} }, def).geometry.bezel
    check("a kept frame lets a floating look float", kept.width === 9 && kept.enabled && kept.frameModes.top === "floating", kept)
    const f = look("floating-islands"); f.bars.top.right.push("stash")
    check("a bar with room keeps its sections", H.normalizeLayout(f) === false && f.bars.top.right.includes("stash"))
}
process.exit(fails ? 1 : 0)
