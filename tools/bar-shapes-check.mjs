#!/usr/bin/env node
// The shapes and buttons of the eight looks (presets/*.json): every look holds the buttons used most, none of them twice on one
// side; the sentence bar's wording (modules/bar/Sentence.js); slanted wings, side notches and notches at the end of a bar.
// Run: node tools/bar-shapes-check.mjs
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
function load(path, names, extra = {}) {
    const out = {}
    vm.runInNewContext(read(path).replace(/^\.(pragma|import).*$/gm, "") + `\n;Object.assign(out, { ${names} })`, { out, Math, Object, Number, Array, String, ...extra })
    return out
}
const plain = v => JSON.parse(JSON.stringify(v))
const Geometry = load("components/Geometry.js", "path, normalizeNotches")
const BG = load("modules/bar/BarGeometry.js", "wingCorners, railWidth, railBay, railMin", { Geometry })
const S = load("modules/bar/Sentence.js", "build, fit, text, length")

// ── every look has the buttons you use most ──
const most = ["launcher", "workspaces", "clock", "bento", "notifications", "volume", "net", "battery", "player", "pinned", "games"]
for (const file of readdirSync(new URL("../presets/", import.meta.url)).filter(f => f.endsWith(".json"))) {
    const L = JSON.parse(read("presets/" + file)).layout || {}, lists = []
    for (const [id, b] of Object.entries(L.bars || {})) {
        if (b.enabled === false || b.mode === "off") continue
        const rolls = b.prism?.enabled === true
        const secs = ["left", "center", "right"].includes(id) ? ["top", "center", "bottom"] : id === "left" || id === "right" ? ["top", "center", "bottom"] : ["left", "center", "right"]
        if (rolls) {
            lists.push(...(b.prism.faces || []).map(f => f.keys))
            for (const w of Object.values(b.prism.wings || {})) lists.push(...(w.faces || []).map(f => f.keys))
            if (b.prism.layout === "wings") continue
        }
        for (const s of secs) if (!(rolls && s === "center")) lists.push(b[s] || [])
        for (const n of b.notches || []) lists.push(n.modules || [])
    }
    lists.push(...Object.values(L.corners || {}))
    const all = lists.flat()
    for (const list of lists) assert.equal(new Set(list).size, list.length, `${file}: a button twice in one group: ${list}`)
    if (all.includes("sentence")) continue                     // its words are those buttons, checked below
    const missing = most.filter(k => !all.includes(k) && !(file === "classic-island.json" && (k === "launcher" || k === "games")))     // the first look, kept as it was; the gamepad is put on it at the first start
    assert.deepEqual(missing, [], `${file} leaves out ${missing}`)
}

// ── the sentence ──
const now = { time: "11:20 PM", temp: "14°", desk: "2", news: "", online: true, wired: false, ssid: "Casa Azul", sound: "62%", muted: false, battery: "80%", low: false, song: "Far Side", playing: true, app: "kitty", unread: 1 }
const full = S.text(S.build(now, 0))
assert.equal(full, "It's 11:20 PM and 14°, on desk 2. You're on Casa Azul, sound at 62%, battery at 80%, and Far Side is playing. Search, or open controls, kitty, a game, 1 message or settings.")
const bare = S.text(S.build({ ...now, temp: "", battery: null, song: "", app: "", unread: 0 }, 0))
assert.equal(bare, "It's 11:20 PM, on desk 2. You're on Casa Azul and sound at 62%. Search, or open controls, a game, messages or settings.")
assert.match(S.text(S.build({ ...now, online: false }, 0)), /\[!\] offline/i)
assert.match(S.text(S.build({ ...now, news: "Signal: See you at eight?" }, 0)), /eight\? Search/)
assert.match(S.text(S.build({ ...now, news: "Signal: Marta" }, 0)), /Marta\. Search/)
for (const level of [0, 1, 2]) for (const s of [now, { ...now, news: "x".repeat(300) }, { ...now, battery: null, song: "" }])
    assert.doesNotMatch(S.text(S.build(s, level)), / {2}|undefined|null|\.\.| ,|NaN/)
assert.ok(S.length(S.fit(now, 120)) < full.length, "a narrow screen gets a shorter sentence")

// ── slanted wings ──
assert.deepEqual(plain(BG.wingCorners("left", false, 30, 40)), { tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 }, bl: { radius: 0, chamfer: 0 }, br: { radius: 0, run: 30, rise: 34 } })
assert.deepEqual(Object.keys(BG.wingCorners("", true, 0, 40)).sort(), ["bl", "br"], "no slant: the free corners keep the bar's own rounding")
assert.equal(BG.wingCorners("", false, 500, 40).bl.run, 40)

// ── side bars with everything in their notch ──
const rail = { width: 8, notches: [{ depth: 38, modules: ["clock"] }] }
assert.equal(BG.railWidth(rail), 8)
assert.equal(BG.railBay(rail), 38)
assert.equal(BG.railWidth({ ...rail, center: ["volume"] }), 32)
assert.equal(BG.railBay({ ...rail, enabled: false }), 0)

// ── a notch that reaches the end of the bar stays clear of the round corner, so the outline never turns back ──
const d = Geometry.path(800, 90, { radius: 20, notches: [{ edge: "bottom", pos: 0.97, width: 300, depth: 40, slope: 50 }] })
const xs = [...d.matchAll(/[ML] (-?[\d.]+) (-?[\d.]+)/g)].map(m => [Number(m[1]), Number(m[2])])
assert.ok(!/NaN/.test(d) && xs.every(([x]) => x >= -0.01 && x <= 800.01))
const low = xs.filter(([, y]) => y > 45).map(([x]) => x)
assert.ok(low.every((x, i) => i === 0 || x <= low[i - 1] + 0.01), "the lower edge runs one way: " + low)

console.log("bar shapes: ok")
