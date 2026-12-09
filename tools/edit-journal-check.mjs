#!/usr/bin/env node
// edit-journal-check — cases for services/state/EditJournal.js (SYS.CFG session undo). Run: node tools/edit-journal-check.mjs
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
const SD = load("StateDiff.js", "changedPaths")
const H = load("StateHelpers.js", "clone")
const EJ = load("EditJournal.js", "record, revert, size, MAX", { SD, H })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const copy = o => JSON.parse(JSON.stringify(o))
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b)

// five edits across three domains, then an external palette change, then revert
const start = { theme: { source: "matugen", motion: "m3" }, geometry: { global: { opacity: 0.9, cornerRadius: 4 } }, layout: { bars: { top: { height: 30, left: ["clock"] } } } }
let live = copy(start), j = []
const edit = (file, fn) => { const before = copy(live[file]); fn(live[file]); j = EJ.record(j, file, before, copy(live[file])) }
edit("geometry", g => { g.global.opacity = 0.5 })
edit("geometry", g => { g.global.cornerRadius = 12 })
edit("layout", l => { l.bars.top.height = 40 })
edit("layout", l => { l.bars.top.left = ["clock", "net"] })
edit("theme", t => { t.motion = "snappy" })
check("five edits, five path records", EJ.size(j) === 5, EJ.size(j))
live.theme.source = "static"   // external: not recorded
const files = EJ.revert(j, live)
check("the five values come back", eq(live.geometry, start.geometry) && eq(live.layout, start.layout) && live.theme.motion === "m3", live)
check("the external palette change stays", live.theme.source === "static", live.theme)
check("revert reports the files it changed", eq(files.sort(), ["geometry", "layout", "theme"]), files)

// last write wins: two edits of the same key undo to the first value
live = { geometry: { global: { opacity: 0.9 } } }; j = []
edit("geometry", g => { g.global.opacity = 0.7 })
edit("geometry", g => { g.global.opacity = 0.4 })
EJ.revert(j, live)
check("two edits of one key undo to the session start", live.geometry.global.opacity === 0.9, live)

// a key the session added is removed again; one it removed comes back
live = { layout: { bars: { top: {} }, gone: 1 } }; j = []
edit("layout", l => { l.bars.top.shape = "notch"; delete l.gone })
EJ.revert(j, live)
check("an added key is unset, a removed key returns", eq(live.layout, { bars: { top: {} }, gone: 1 }), live)

// an edit changed again from outside after the session wrote it keeps the outside value
live = { geometry: { global: { opacity: 0.9 } } }; j = []
edit("geometry", g => { g.global.opacity = 0.5 })
live.geometry.global.opacity = 0.3
EJ.revert(j, live)
check("a value changed again from outside is kept", live.geometry.global.opacity === 0.3, live)

// cap: the oldest entries roll off
live = { hud: { n: 0 } }; j = []
for (let i = 1; i <= EJ.MAX + 20; i++) edit("hud", h => { h.n = i })
check("journal is capped", EJ.size(j) === EJ.MAX, EJ.size(j))
check("a whole-domain swap is not an edit", EJ.record([], "hud", null, { a: 1 }).length === 0)
process.exit(fails ? 1 : 0)
