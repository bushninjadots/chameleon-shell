#!/usr/bin/env node
// invariants-check — cases for services/state/Invariants.js (StateDoctor / chameleon-doctor). Run: node tools/invariants-check.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = readFileSync(fileURLToPath(new URL("../services/state/Invariants.js", import.meta.url)), "utf8")
const I = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") + "\n;Object.assign(I, { check, fatal })", { I, JSON, isFinite })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const fat = d => I.fatal(I.check(d)).map(f => f.file + "." + f.path)

const good = { layout: { bars: { top: { enabled: true, height: 30 }, bottom: { enabled: true, height: 22 } } },
               geometry: { global: { opacity: 0.92, cornerRadius: 4, borderSize: 1 }, bars: { top: {}, bottom: {} } },
               theme: { source: "matugen", tokens: { accentSignal: "#ff4d29", glass: "rgba(0,0,0,0.4)" } }, hud: {}, hypr: {} }
check("defaults-like state is clean", I.check(good).length === 0, I.check(good))
check("bar height 2 is fatal", fat({ layout: { bars: { top: { height: 2 } } } }).join() === "layout.bars.top.height", fat({ layout: { bars: { top: { height: 2 } } } }))
check("a disabled thin bar is fine", fat({ layout: { bars: { top: { enabled: false, height: 2 } } } }).length === 0)
check("opacity 0.05 is fatal", fat({ geometry: { global: { opacity: 0.05 } } }).join() === "geometry.global.opacity")
check("per-bar opacity is checked", fat({ geometry: { bars: { top: { opacity: 0 } } } }).join() === "geometry.bars.top.opacity")
check("opacity 0.15 only warns", fat({ geometry: { global: { opacity: 0.15 } } }).length === 0 && I.check({ geometry: { global: { opacity: 0.15 } } })[0].level === "warn")
check("non-numeric radius is fatal", fat({ geometry: { global: { cornerRadius: "x" } } }).length === 1)
check("bad token colour warns", I.check({ theme: { tokens: { a: "#zzz" } } }).some(f => f.level === "warn" && f.path === "tokens.a"))
check("locked palette is a note", I.check({ theme: { lockPalette: true } }).some(f => f.level === "note"))
check("empty domains are clean", I.check({}).length === 0, I.check({}))

// Source invariant: every QML animation duration goes through Theme.animMs (speed preset, reduced motion). A literal
// `duration: <digits>` is flagged outside lock/ (its own process, no Theme) and modules/pet/ (its own clock). A plain
// hold may read `Theme.animMs(n) || n` to survive reduced motion. Property defaults (`property int duration: 420`)
// and JS object fields (`, duration: 220`) are not animation assignments and are not matched.
{
    const { readdirSync } = await import("node:fs")
    const { join, relative } = await import("node:path")
    const repo = fileURLToPath(new URL("..", import.meta.url))
    const skip = new Set([".git", "node_modules", ".agents", ".claude", "lock", "result"])
    const hits = []
    const walk = dir => {
        for (const e of readdirSync(dir, { withFileTypes: true })) {
            const p = join(dir, e.name), rel = relative(repo, p)
            if (e.isDirectory()) { if (!skip.has(e.name) && rel !== join("modules", "pet")) walk(p); continue }
            if (!e.name.endsWith(".qml")) continue
            readFileSync(p, "utf8").split("\n").forEach((l, i) => {
                if (/(?:^|[{;])\s*duration:\s*\d/.test(l)) hits.push(rel + ":" + (i + 1) + "  " + l.trim().slice(0, 90))
            })
        }
    }
    walk(repo)
    check("no literal QML durations outside lock/ and modules/pet/ (use Theme.animMs)", hits.length === 0, hits)
}
process.exit(fails ? 1 : 0)
