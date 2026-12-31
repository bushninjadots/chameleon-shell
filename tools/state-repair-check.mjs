#!/usr/bin/env node
// state-repair-check — one bad or retired value must not cost the rest of a settings file (services/state/StateRepair.js),
// and changing look keeps personal choices (PresetApply.js, StateHelpers.mergePresetTheme).
// Run: node tools/state-repair-check.mjs
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = (p, globals = {}) => {
    const ctx = vm.createContext(globals)
    vm.runInContext(read(p).replace(/^\.(pragma|import).*$/gm, ""), ctx)
    return ctx
}
const plain = v => JSON.parse(JSON.stringify(v))
const V = vm.createContext({})
vm.runInContext(validatorSource(), V)
const R = load("services/state/StateRepair.js", { V })
const H = load("services/state/StateHelpers.js")
const PA = load("services/state/PresetApply.js", { H })
// the literal `defaults` object of a state slice
const defaultsOf = f => vm.runInNewContext("(" + /readonly property var defaults: \((\{[\s\S]*?\n    \})\)/.exec(read("services/state/" + f))[1] + ")")
const defs = { layout: defaultsOf("LayoutState.qml"), theme: defaultsOf("ThemeState.qml") }

// ── retired values are replaced everywhere they are stored ──
const geo = { global: { border: "brackets", cornerRadius: 9 }, bars: { top: { border: "clamps" } } }
assert.equal(R.migrateRetired("geometry", geo), true)
assert.deepEqual(plain(geo), { global: { border: "hairline", cornerRadius: 9 }, bars: { top: { border: "hairline" } } })
assert.equal(R.migrateRetired("geometry", geo), false, "nothing left to replace")
assert.equal(R.migrateRetired("hud", { frames: { border: "brackets" } }), false, "only layout and geometry hold border styles")

// the pirate radio, the spoken news and the Front page widget are gone: old settings lose only those
const oldBar = { bars: { top: { left: ["workspaces"], right: ["volume", "radio", "games"] } }, moduleOverrides: { "top.right.expander": { modules: ["radio", "net"] } }, pinnedApps: ["radio"], radio: { placed: true }, news: { enabled: true }, inkline: { news: true } }
assert.equal(R.migrateRetired("layout", oldBar), true)
assert.deepEqual(JSON.parse(JSON.stringify(oldBar)), { bars: { top: { left: ["workspaces"], right: ["volume", "games"] } }, moduleOverrides: { "top.right.expander": { modules: ["net"] } }, pinnedApps: ["radio"], inkline: { news: true } })
assert.equal(R.migrateRetired("layout", oldBar), false)
const oldDesk = { desktopWidgets: { "DP-1": [{ id: "a", type: "clock" }, { id: "b", type: "paper" }] } }
assert.equal(R.migrateRetired("hud", oldDesk), true)
assert.deepEqual(oldDesk.desktopWidgets["DP-1"].map(w => w.type), ["clock"])
for (const [k, map] of Object.entries(R.retired)) for (const [old, now] of Object.entries(map)) {
    assert.ok(!V.enums[k].includes(old), `${k}: ${old} is retired but still accepted`)
    assert.ok(V.enums[k].includes(now), `${k}: ${old} is replaced by an unknown value ${now}`)
}

// ── only the bad value goes ──
const fix = (doc, def = defs.layout, file = "layout") => {
    const dropped = plain(R.repairDocument(file, doc, def))
    assert.equal(V.checkDocument(file, doc, def), "", "repaired document passes the full check")
    return { dropped, doc: plain(doc) }
}
let r = fix({ clockFormat: "HH:mm", wallBackdrop: "gone-option", dnd: true })
assert.deepEqual(r, { dropped: ["wallBackdrop"], doc: { clockFormat: "HH:mm", dnd: true } })
r = fix({ bars: { top: { height: 34, shape: "blob", left: ["clock"] }, bottom: { mode: "dock" } } })
assert.deepEqual(r, { dropped: ["bars.top.shape"], doc: { bars: { top: { height: 34, left: ["clock"] }, bottom: { mode: "dock" } } } })
r = fix({ bars: "nope", clockFormat: "HH:mm" })
assert.deepEqual(r, { dropped: ["bars"], doc: { clockFormat: "HH:mm" } }, "wrong type")
r = fix({ moduleOverrides: { "top.right.net": { fill: "glass", border: "zigzag" } } })
assert.deepEqual(r, { dropped: ["moduleOverrides.top.right.net.border"], doc: { moduleOverrides: { "top.right.net": { fill: "glass" } } } }, "dotted module keys")
r = fix({ bars: { top: { notches: [{ width: 300, height: -4 }, { width: 200 }] } } })
assert.deepEqual(r, { dropped: ["bars.top.notches.0.height"], doc: { bars: { top: { notches: [{ width: 300 }, { width: 200 }] } } } }, "a list keeps its good items")
r = fix({ activityPill: { enabled: true, events: ["music", "gone"] } })
assert.deepEqual(r, { dropped: ["activityPill.events"], doc: { activityPill: { enabled: true } } }, "a list of names falls back whole")
r = fix(JSON.parse('{"clockFormat":"HH:mm","weather":{"__proto__":{"x":1},"units":"metric"}}'))
assert.deepEqual(r.doc, { clockFormat: "HH:mm", weather: { units: "metric" } }, "forbidden keys")
r = fix({ mode: "sepia", reducedMotion: true }, defs.theme, "theme")
assert.deepEqual(r, { dropped: ["mode"], doc: { reducedMotion: true } })
assert.deepEqual(fix(H.clone(defs.layout)).dropped, [], "defaults need no repair")

// the frame glow, frame music and Prism rules (StateRules.js) lose only the bad value too
r = fix({ frame: { litEdge: { enabled: true, glow: 99, edge: "bottom" } } }, defaultsOf("GeometryState.qml"), "geometry")
assert.deepEqual(r, { dropped: ["frame.litEdge.glow"], doc: { frame: { litEdge: { enabled: true, edge: "bottom" } } } })

// ── changing look keeps personal choices ──
const personal = { mediaOnline: false, translationMyMemory: true, dnd: true, contextAutoPower: true, launcherStyle: "classic", launcherSilk: "off",
    inkLevel: "light", inkBackdrop: "off", inkGlyph: "spiral", pointerInk: "off", arrivalMode: "ambient", arrivalIntensity: 0.2, overviewInk: "off", overviewLook: "canvas", switcherStyle: "index",
    inkline: { enabled: true, line: "day", sound: false, pictures: true, news: false, search: "own" }, profile: { name: "me" }, deskWidgets: { enabled: true, x: 1, y: 2 }, deskHud: true, textSize: "large" }
const player = { enabled: true, place: "top-right", size: 180, closed: "drop", trigger: "click", cover: "ink" }
const mine = H.merge(defs.layout, Object.assign({ inkwell: player }, personal))
const presets = Object.fromEntries(readdirSync(new URL("../presets/", import.meta.url)).filter(f => f.endsWith(".json")).map(f => [f.slice(0, -5), JSON.parse(read("presets/" + f))]))
const go = (name, cur) => plain(PA.apply(presets[name], cur, { layout: defs.layout, theme: defs.theme, geometry: {}, hud: {}, hypr: {} }))
const start = { layout: mine, theme: H.merge(defs.theme, { fonts: { ui: "Mine" }, windowInkMove: false, windowInkWorkspace: false }), geometry: {}, hud: {}, hypr: {} }
for (const name of Object.keys(presets)) {
    const out = go(name, start)
    for (const k of Object.keys(personal)) assert.deepEqual(out.layout[k], plain(mine[k]), `${name} keeps ${k}`)
    if (!presets[name].layout.inkwell) assert.deepEqual(out.layout.inkwell, plain(mine.inkwell), `${name} leaves the music player alone`)
    if (!presets[name].theme.fonts) assert.equal(out.theme.fonts.ui, "Mine", `${name} keeps the fonts`)
    assert.equal(out.theme.windowInkMove || out.theme.windowInkWorkspace, false, `${name} keeps the window ink switches`)
    for (const k of ["layout", "theme"]) assert.equal(V.checkDocument(k, out[k], defs[k]), "", `${name} ${k} is valid`)
}
// a look's music player and fonts leave with the look, through any chain of looks
const step = (cur, name) => Object.assign({}, cur, go(name, cur))
const off = Object.assign({}, start, { layout: H.merge(mine, { inkwell: { enabled: false } }) })
presets.corner = { layout: { inkwell: { enabled: true, place: "bottom-right", size: 154 } }, theme: { lockPalette: true, fonts: { ui: "Inter" } } }   // a look with its own player and fonts
let s = step(off, "corner")
assert.deepEqual([s.layout.inkwell.enabled, s.layout.inkwell.place, s.layout.inkwell.closed, s.theme.fonts.ui], [true, "bottom-right", "drop", "Inter"])
s = step(s, "neon-noir")
assert.deepEqual([s.layout.inkwell.place, s.layout.inkwell.size, s.theme.fonts.ui], ["top-right", 150, "Mine"])
s = step(step(s, "neon-noir"), "minimal-islands")
assert.deepEqual(s.layout.inkwell, plain(off.layout.inkwell)); assert.equal(s.layout.lookInkwell, undefined); assert.equal(s.theme.fonts.ui, "Mine")
s = step(off, "neon-noir"); s.layout.inkwell.place = "top-left"
s = step(s, "minimal-islands")
assert.deepEqual([s.layout.inkwell.place, s.layout.inkwell.enabled], ["top-left", false], "a place you moved it to yourself stays")

// ── the tall bars of 2026-12-31 become slim, once, and only where nobody changed them ──
const grown = (more, clock) => ({ look: "prism-wings", bars: { top: Object.assign({ height: 46 }, more) }, moduleOverrides: { "top.center.clock": Object.assign({ clockStyle: "large" }, clock) } })
let tall = grown()
assert.equal(R.migrateRetired("layout", tall), true)
assert.deepEqual([tall.bars.top.height, tall.moduleOverrides], [40, {}])
tall.bars.top.height = 46
assert.equal(R.migrateRetired("layout", tall), false, "a height chosen afterwards stays")
assert.equal(R.migrateRetired("layout", grown({ height: 50 })), false)
tall = Object.assign(grown({ height: 42, notches: [{ width: 340, depth: 30, slope: 24 }] }), { look: "classic-island", moduleOverrides: { "top.notch0.clock": { clockStyle: "large", accent: "x" } } })
R.migrateRetired("layout", tall)
assert.deepEqual(plain(tall), { look: "classic-island", bars: { top: { height: 34, notches: [{ width: 340, depth: 16, slope: 13 }] } }, moduleOverrides: { "top.notch0.clock": { accent: "x" } } })

// ── Do Not Disturb lets critical alerts through ──
const ns = read("services/NotificationService.qml")
assert.match(ns, /toastActive && \(!root\.dnd \|\| list\[i\]\.urgency === "critical"\)/)
assert.match(ns, /toastActive: \(!root\.dnd \|\| n\.urgency === NotificationUrgency\.Critical\)/)
for (const f of ["modules/notif/NotifToasts.qml", "modules/bar/NotchTicker.qml"]) assert.ok(!/NotificationService\.dnd/.test(read(f)), f + " hides alerts on DND by itself")
console.log("state-repair-check: passed")
