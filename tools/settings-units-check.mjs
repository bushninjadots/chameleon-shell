#!/usr/bin/env node
// settings-units-check — SYS.CFG controls that write several state keys as one unit must reset that whole unit.
//
// Why: a control whose reset only knows one of its keys tears state. BAR › STYLE wrote barStyle + skin +
// bars.top.enabled but its ↺ reset barStyle alone, leaving a classic style with a themed skin and no top bar;
// the bottom-bar MODE picker wrote the whole bars.bottom object and its ↺ wiped height, attach and notches.
// A control fixes this with `resetAction:` (see CustomizerPicker/CustomizerSlider/TacticalToggle/QuickSwitch),
// a slider writing a container list marks itself `resettable: false`, and anything justified can opt out with
// `// units-check: allow <reason>` inside its block.
//
// Run: node tools/settings-units-check.mjs
import { readFileSync, readdirSync, statSync } from "node:fs"
import { join, relative } from "node:path"

const root = new URL("..", import.meta.url).pathname
// every surface that edits ShellState: SYS.CFG (and its pen cards) plus the live bar editor
const UI_DIRS = [join(root, "modules/customizer"), join(root, "modules/editor"),
                 join(root, "modules/inkwell"), join(root, "modules/bento")]
const TYPES = ["CustomizerPicker", "CustomizerFlowPicker", "CustomizerSlider", "TacticalToggle", "QuickSwitch", "EditorRow"]
// paths that are objects/lists in the state slices: a ↺ aimed at one of these wipes siblings
const CONTAINERS = new Set([
    "notches", "pinnedApps", "prism", "faces", "wings", "events", "corners",
    "screenProfiles", "workspaceLayouts", "moduleOverrides", "tokens", "restore",
    "hud", "glass", "penBar", "inkwell", "inkline", "bezel", "frame", "windowFocus", "global"
])

function walk(dir) {
    const out = []
    for (const name of readdirSync(dir)) {
        const p = join(dir, name)
        const st = statSync(p)
        if (st.isDirectory()) out.push(...walk(p))
        else if (name.endsWith(".qml")) out.push(p)
    }
    return out
}

// matching } for the { at `open`, skipping strings and comments
function matchBrace(text, open) {
    let depth = 0, i = open, quote = null
    while (i < text.length) {
        const c = text[i]
        if (quote) {
            if (c === "\\") { i += 2; continue }
            if (c === quote) quote = null
        } else if (c === '"' || c === "'" || c === "`") quote = c
        else if (c === "/" && text[i + 1] === "/") { const j = text.indexOf("\n", i); i = j < 0 ? text.length : j; continue }
        else if (c === "/" && text[i + 1] === "*") { const j = text.indexOf("*/", i); i = j < 0 ? text.length : j + 2; continue }
        else if (c === "{") depth++
        else if (c === "}") { depth--; if (depth === 0) return i }
        i++
    }
    return -1
}

function functionBodies(text) {
    const out = new Map()
    const rx = /\bfunction\s+(\w+)\s*\(/g
    let m
    while ((m = rx.exec(text))) {
        const open = text.indexOf("{", m.index)
        if (open < 0) continue
        const close = matchBrace(text, open)
        if (close > 0) out.set(m[1], text.slice(open, close + 1))
    }
    return out
}

// Concrete state paths a piece of code writes. A `"prefix." + expr` write is a prefix, not a leaf:
// recorded separately so it can satisfy a declared path without pretending to be exact.
function writes(text, { concrete, prefixes }) {
    const add = (file, path) => concrete.add(file + "." + path)
    for (const m of text.matchAll(/ShellState\.set\(\s*"(\w+)"\s*,\s*"([^"$]*)"\s*\+/g)) prefixes.add(m[1] + "." + m[2])
    for (const m of text.matchAll(/ShellState\.set\(\s*"(\w+)"\s*,\s*"([^"]+)"\s*,/g)) add(m[1], m[2])
    for (const m of text.matchAll(/\.setBar\(\s*"([^"]+)"\s*,/g)) add("layout", "bars.<id>." + m[1])
    for (const m of text.matchAll(/\.setG\(\s*"([^"]+)"\s*,/g)) add("geometry", "global." + m[1])
    for (const m of text.matchAll(/\.setModule\(\s*[^,]+,\s*"([^"]+)"/g)) add("layout", "moduleOverrides.<mk>." + m[1])
    for (const m of text.matchAll(/\.setHyprOption\(\s*"([^"]+)"/g)) add("hypr", m[1])
    for (const m of text.matchAll(/\.hypr\(\s*"([^"]+)"/g)) add("hypr", m[1])
    // setModuleMany(mk, { a: 1, b: 2 }) writes one override per key: the editor's multi-key unit
    for (const m of text.matchAll(/\.setModuleMany\(\s*[^,]+,\s*\{/g)) {
        const open = text.indexOf("{", m.index + m[0].length - 1)
        const close = matchBrace(text, open)
        if (close < 0) continue
        for (const key of topLevelKeys(text.slice(open + 1, close))) add("layout", "moduleOverrides.<mk>." + key)
    }
}

// keys of an object literal at depth 0 ("a: 1, b: {c: 2}" -> a, b)
function topLevelKeys(body) {
    const out = [], parts = []
    let depth = 0, buf = "", quote = null
    for (let i = 0; i < body.length; i++) {
        const c = body[i]
        if (quote) { buf += c; if (c === quote) quote = null; continue }
        if (c === '"' || c === "'" || c === "`") { quote = c; buf += c; continue }
        if ("{[(".includes(c)) depth++
        if ("}])".includes(c)) depth--
        if (c === "," && depth === 0) { parts.push(buf); buf = ""; continue }
        buf += c
    }
    parts.push(buf)
    for (const part of parts) {
        const k = /^\s*([A-Za-z_$][\w$]*)\s*:/.exec(part)
        if (k) out.push(k[1])
    }
    return out
}

function collect(body, helpers, depth = 0) {
    const concrete = new Set(), prefixes = new Set()
    writes(body, { concrete, prefixes })
    if (depth < 2) {
        for (const m of body.matchAll(/\b\w+\.(\w+)\s*\(/g)) {
            const h = helpers.get(m[1])
            if (!h) continue
            const sub = collect(h, helpers, depth + 1)
            sub.concrete.forEach(p => concrete.add(p))
            sub.prefixes.forEach(p => prefixes.add(p))
        }
    }
    return { concrete, prefixes }
}

function labelOf(body) {
    const m = /label:\s*(?:qsTr\()?"([^"]*)"/.exec(body) || /text:\s*(?:qsTr\()?"([^"]*)"/.exec(body)
    return m ? m[1] : ""
}

const problems = []
let inspected = 0
for (const file of UI_DIRS.flatMap(walk)) {
    const text = readFileSync(file, "utf8")
    const rel = relative(root, file)
    const helpers = functionBodies(text)
    for (const type of TYPES) {
        const rx = new RegExp("\\b" + type + "\\s*\\{", "g")
        let m
        while ((m = rx.exec(text))) {
            const open = text.indexOf("{", m.index + type.length)
            const close = matchBrace(text, open)
            if (close < 0) continue
            const body = text.slice(open, close + 1)
            if (/\/\/\s*units-check:\s*allow/.test(body)) continue
            const { concrete, prefixes } = collect(body, helpers)
            if (!concrete.size && !prefixes.size) continue
            inspected++
            const line = text.slice(0, m.index).split("\n").length
            const label = labelOf(body)
            const hasReset = /\bresetAction\s*:/.test(body) || /\bresetFn\s*:/.test(body)
            const notResettable = /\bresettable\s*:\s*false/.test(body)
            const declared = /settingPath:\s*"([^"]+)"/.exec(body)
            const declaredFile = /settingFile:\s*"([^"]+)"/.exec(body)
            const where = `${rel}:${line} (${type}${label ? " " + JSON.stringify(label) : ""})`

            // 1. a multi-key unit with a ↺ that only knows one key
            const paths = [...concrete]
            if (paths.length > 1 && !hasReset) {
                problems.push(`${where}: writes ${paths.length} keys but supplies no resetAction — its ↺ would revert one\n    ${paths.join("\n    ")}`)
            }
            // 2. a ↺ aimed at a container (list/object) instead of a leaf
            if (!hasReset && !notResettable) {
                for (const p of paths) {
                    const parts = p.split(".")
                    const leaf = parts[parts.length - 1]
                    const wholeBar = /^layout\.bars\.[^.]+$/.test(p)
                    if (wholeBar || (CONTAINERS.has(leaf) && parts.length > 2)) {
                        problems.push(`${where}: reset target ${p} is a container — its ↺ would wipe every sibling (set settingPath to a leaf, add resetAction, or resettable: false)`)
                    }
                }
            }
            // 3. a declared reset target the control never writes
            if (declared && declaredFile && !hasReset) {
                const target = declaredFile[1] + "." + declared[1]
                const covered = concrete.has(target) || [...concrete].some(p => target.startsWith(p + ".")) ||
                    [...prefixes].some(p => target.startsWith(p))
                if (!covered) problems.push(`${where}: declares reset target ${target} but never writes it (${paths.join(", ") || "no concrete write"})`)
            }
            // 4. the editor's EditorRow: its resetFn must name every key its option patch writes
            if (type === "EditorRow" && /\bresetFn\s*:/.test(body)) {
                const written = new Set([...concrete]
                    .filter(p => p.includes("moduleOverrides.<mk>."))
                    .map(p => p.slice(p.lastIndexOf(".") + 1)))
                const resetKeys = new Set([...body.matchAll(/resetModule\(\s*[^,]+,\s*"([^"]+)"/g)].map(x => x[1]))
                const missing = [...written].filter(k => !resetKeys.has(k))
                if (missing.length) {
                    problems.push(`${where}: option patch writes ${[...written].join(", ")} but resetFn only resets ${[...resetKeys].join(", ") || "nothing"} (missing: ${missing.join(", ")})`)
                }
            }
        }
    }
}

if (problems.length) {
    console.error(`[!] settings-units-check: ${problems.length} unit problem(s)`)
    for (const p of problems) console.error("  " + p)
    process.exit(1)
}
console.log(`settings-units-check: ${inspected} settings units OK`)
