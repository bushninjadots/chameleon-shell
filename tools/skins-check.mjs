#!/usr/bin/env node
// skins-check — what a skin holds and what stays yours (services/skins/SkinLook.js), and how skins are kept on disk
// (tools/skins.py, in a throwaway folder). No screen needed.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { runInNewContext } from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const L = runInNewContext(readFileSync(join(root, "services/skins/SkinLook.js"), "utf8").replace(/^\.pragma library\s*/m, "") + "\nthis")
const plain = v => JSON.parse(JSON.stringify(v))
let checks = 0
const eq = (a, b, why) => { assert.deepEqual(plain(a), b, why); checks++ }
const yes = (v, why) => { assert.ok(v, why); checks++ }

// ── what is in a skin ──
const now = () => ({
    theme: { source: "matugen", mode: "dark", shadow: 3, reducedMotion: true, version: 4 },
    geometry: { global: { gap: 4 }, version: 2, hyprPersist: { "decoration:rounding": 8, "input:kb_layout": "es", "general:gaps_in": 5 } },
    layout: { bars: { top: { enabled: true, mode: "normal", edge: "top", height: 34, gapsOut: 6, notches: [{ depth: 16 }] } }, weather: { place: "home" }, textSize: 1.2, pinnedApps: ["a"] },
    hud: { desktopWidgets: { A: [{ type: "clock", fill: "frameless", x: 1, y: 2, w: 3, h: 4 }, { type: "notes", fill: "glass", x: 10, y: 20, w: 30, h: 40 }] }, petMemory: 7, frameWidgets: { on: true, apps: ["mine"] } },
    hypr: { decoration: { blur: true }, monitors: ["mine"] }
})
const other = () => ({
    theme: { source: "matugen", mode: "light", shadow: 9 }, geometry: { global: { gap: 12 }, hyprPersist: { "decoration:rounding": 0 } },
    layout: { bars: { top: { enabled: true, mode: "normal", height: 20 } } }, hud: { desktopWidgets: {}, frameWidgets: { on: false } }, hypr: { decoration: { blur: false } }
})
const mine = L.of(now(), "/w/one.jpg"), theirs = L.of(other(), "/w/two.jpg")
eq(mine.wall, { path: "/w/one.jpg", theme: { source: "matugen", mode: "dark" } })
eq(mine.bars.theme, { shadow: 3 }, "reduced motion is about you")
eq(Object.keys(mine.bars.layout), ["bars"], "your place, text size and apps are not in a skin")
eq(mine.bars.geometry.hyprPersist, { "decoration:rounding": 8, "general:gaps_in": 5 }, "nor is your keyboard")
eq(mine.bars.hud.frameWidgets, { on: true })
yes(!("petMemory" in mine.bars.hud) && !("monitors" in mine.bars.hypr))

// ── putting one on ──
const start = now(), both = L.wear(start, theirs, { wall: true, bars: true })
eq(start, now(), "the settings given are not changed")
eq(both.theme, { source: "matugen", mode: "light", shadow: 9, reducedMotion: true, version: 4 })
eq([both.layout.weather, both.layout.textSize, both.layout.pinnedApps, both.hud.petMemory, both.hypr.monitors], [{ place: "home" }, 1.2, ["a"], 7, ["mine"]])
eq(both.geometry.hyprPersist, { "input:kb_layout": "es", "decoration:rounding": 0 })
eq(both.hud.frameWidgets, { on: false, apps: ["mine"] })
const wall = L.wear(now(), theirs, { wall: true, bars: false })
eq([wall.theme.mode, wall.theme.shadow, wall.layout, wall.geometry], ["light", 3, now().layout, now().geometry], "only the colours")
const bars = L.wear(now(), theirs, { wall: false, bars: true })
eq([bars.theme.mode, bars.theme.shadow, bars.geometry.global.gap], ["dark", 9, 12], "only the bars")
yes(L.same(L.of(L.wear(both, mine, { wall: true, bars: true }), "/w/one.jpg"), mine, other()), "going back is exactly what it was")

// ── the same, or changed? ──
yes(L.same(mine, L.of(now(), "/w/one.jpg"), other()))
yes(!L.same(mine, theirs, other()) && !L.same(mine, L.of(now(), "/w/two.jpg"), other()))
yes(L.same(mine, L.of(now(), "/w/two.jpg"), other(), "bars"), "another wallpaper, the same bars")
const later = Object.assign({}, other(), { theme: Object.assign({}, other().theme, { newThing: 1 }) })
yes(L.same(theirs, L.of(later, "/w/two.jpg"), later), "a setting that came with an update is not a change")

// ── where the glass is, names, words ──
eq(L.panels(mine, "A", 1920, 1080), [[10, 20, 30, 40, false], [0, 0, 1920, 62, true]])
eq(L.panels(null, "A", 1920, 1080), [])
eq(L.panels({ bars: { layout: { bars: { bottom: { enabled: true, mode: "off", height: 30 } } } } }, "A", 100, 100), [], "a bar that is off")
eq(L.suggest("/a/misty_forest-4k.jpg", []), "Misty forest")
eq(L.suggest("/a/misty_forest.jpg", ["misty Forest", "Misty forest 2"]), "Misty forest 3")
eq(L.suggest("/a/wallhaven-9dkk2w1.png", []), "Skin")
eq(L.suggest("", ["Skin"]), "Skin 2")
yes(/2 widgets · one\.jpg$/.test(L.describe(mine)), L.describe(mine))
eq(typeof L.describe({}), "string")
yes(!("polluted" in L.clone(JSON.parse('{"__proto__": {"polluted": 1}, "a": 1}'))))

// ── on disk ──
const dir = mkdtempSync(join(tmpdir(), "skins-check-"))
try {
    const state = join(dir, "state"), run = join(dir, "run"), kept = join(state, "skins")
    mkdirSync(state); mkdirSync(run)
    const env = { ...process.env, CHAMELEON_STATE_DIR: state, XDG_RUNTIME_DIR: run }
    const call = (args, doc) => JSON.parse(spawnSync("python3", ["-I", join(root, "tools/skins.py"), ...args], { env, input: doc === undefined ? "" : typeof doc === "string" ? doc : JSON.stringify(doc), encoding: "utf8" }).stdout)
    let n = 0
    const pic = () => { const f = join(run, "p" + ++n + ".jpg"); writeFileSync(f, "picture " + n); return f }
    const good = (...a) => { const r = call(...a); yes(r.ok, JSON.stringify(r)); return r }
    const bad = (...a) => { const r = call(...a); yes(!r.ok && r.error, JSON.stringify(r)) }

    eq(good(["list"]).skins, [])
    eq(statSync(kept).mode & 0o777, 0o700, "for you alone")
    let r = good(["save", "  Night \n desk ", pic()], { ...mine, junk: 1 })
    const a = r.id
    eq([r.skins[0].name, r.worn, r.skins[0].gone, "junk" in r.skins[0], existsSync(r.skins[0].picture), existsSync(join(run, "p1.jpg"))], ["Night desk", a, true, false, true, false])
    eq(statSync(join(kept, a + ".json")).mode & 0o777, 0o600)
    bad(["save", "   "], mine); bad(["save", "x"], "not json"); bad(["save", "x"], { wall: {} })
    const outside = join(dir, "secret.jpg"), link = join(run, "link.jpg")
    writeFileSync(outside, "s"); symlinkSync(outside, link)
    r = good(["save", "Day", outside], theirs)
    const b = r.id
    eq([r.skins[0].id, r.skins[0].picture, existsSync(outside)], [b, "", true], "a picture from elsewhere is not taken")
    bad(["picture", b, link]); yes(existsSync(outside))
    good(["picture", b, pic()])
    r = good(["update", b, pic()], mine)
    eq([r.skins[0].name, r.skins[0].wall.path], ["Day", "/w/one.jpg"])
    eq(readdirSync(kept).filter(f => f.startsWith(b) && f.endsWith(".jpg")).length, 1, "the old picture went away")
    eq(good(["rename", b, "Noon"]).skins[0].name, "Noon")
    for (const id of ["../x", "/etc/passwd", "s1", "before", ""]) { bad(["remove", id]); bad(["rename", id, "x"]) }

    r = good(["remove", b])
    eq([r.skins.map(s => s.id), r.worn], [[a], ""])
    r = good(["undo"])
    eq([r.skins.map(s => s.id), r.worn, existsSync(r.skins[0].picture)], [[b, a], b, true], "all of it comes back, also that it was on")
    bad(["undo"])
    good(["remove", a]); r = good(["remove", b]); good(["undo"])
    eq(good(["list"]).skins.map(s => s.id), [b], "only the last one comes back")

    r = good(["before", pic(), "--worn", b], theirs)
    eq([r.before.was, r.before.wall.path, r.skins.length], [b, "/w/two.jpg", 1])
    good(["before", "--worn", "-"], mine)
    eq(readdirSync(kept).filter(f => /^before.*jpg$/.test(f)), [], "one way back, one picture")
    eq(good(["worn", "-"]).worn, "")
    writeFileSync(join(kept, "s123456789.json"), "{broken")
    eq(good(["list"]).skins.length, 1, "a broken file hides nothing else")
    bad(["look", "A", outside]); bad(["look", "A;b", join(run, "x.ppm")]); bad(["nonsense"])
    eq(readdirSync(kept).filter(f => f.endsWith(".tmp")), [])
} finally { rmSync(dir, { recursive: true, force: true }) }

console.log(`skins-check: ${checks} checks passed`)
