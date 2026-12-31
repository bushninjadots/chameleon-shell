#!/usr/bin/env node
// blur-list-check — every window of the shell is either on the list Hyprland blurs or on the list that stays sharp on purpose
// (services/hypr/HyprGlassConfig.js), and neither list names a window that is gone. Run: node tools/blur-list-check.mjs
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"
import { join } from "node:path"
import { runInNewContext } from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const HG = runInNewContext(readFileSync(join(root, "services/hypr/HyprGlassConfig.js"), "utf8").replace(/^\.pragma library/m, "")
    + "\n;({ rule: BLUR_NAMESPACE_REGEX, shadow: SHADOW_NAMESPACE_REGEX, lua: blurLayerLua, clear: CLEAR_NAMESPACES, layers: LAYER_NAMESPACES })", { Math, Number })
const blurred = new RegExp(HG.rule), clear = new Set(Array.from(HG.clear, n => "chameleon-" + n))
const sides = { barId: ["left", "right"], cornerId: ["tl", "tr", "bl", "br"] }

const walk = d => readdirSync(join(root, d), { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(d + "/" + e.name) : e.name.endsWith(".qml") ? [d + "/" + e.name] : [])
const found = new Map()
for (const f of ["shell.qml", ...["modules", "components", "services"].flatMap(walk)]) {
    for (const [, value] of readFileSync(join(root, f), "utf8").matchAll(/WlrLayershell\.namespace:([^\n]*)/g)) {
        const made = value.match(/"(chameleon-[a-z-]*)" \+ (barId|cornerId)(?: \+ "([a-z-]*)")?/)
        const names = made ? sides[made[2]].map(s => made[1] + s + (made[3] || "")) : [...value.matchAll(/"(chameleon-[a-z-]+)"/g)].map(m => m[1])
        assert.ok(names.length, `${f}: a window name this check can't read:${value}`)
        for (const n of names) found.set(n, f)
    }
}
assert.ok(found.size > 50, "the windows were not found")
for (const [n, f] of found) {
    assert.ok(blurred.test(n) || clear.has(n), `${n} (${f}) is on neither list: add it to BLUR_NAMESPACE_REGEX when it is glass, or to CLEAR_NAMESPACES`)
    assert.ok(!(blurred.test(n) && clear.has(n)), n + " is on both lists")
}
for (const n of clear) assert.ok(found.has(n), n + " is on the sharp list, but no window has that name")
for (const [n] of HG.layers) assert.ok(found.has(n), n + " has a glass preset, but no window has that name")
// each plain word of the rule names a window
for (const w of HG.rule.match(/\((.*)\)\$$/)[1].split("|").filter(w => /^[a-z-]+$/.test(w))) assert.ok(found.has("chameleon-" + w), `chameleon-${w} is blurred, but no window has that name`)
// the windows that draw the shadow of a panel: frosted ones, each with PanelShadows in its file, and no such file left out
const casts = new RegExp(HG.shadow), files = new Set([...found].filter(([n]) => casts.test(n)).map(([, f]) => f))
for (const [n] of found) if (casts.test(n)) assert.ok(blurred.test(n), n + " starts its frost later, but is not blurred")
for (const f of files) if (!/Inkform/.test(f)) assert.match(readFileSync(join(root, f), "utf8"), /(Panel|Bar)Shadows \{/, f + " is in SHADOW_NAMESPACE_REGEX and draws no shadow")
const veiled = new Set(["modules/deck/CommandDeck.qml", "modules/essentials/TaskManagerDrawer.qml", "modules/essentials/PolkitDialog.qml"])      // a dark veil lies behind these: all frosted anyway
for (const f of new Set(found.values())) if (/PanelShadows \{/.test(readFileSync(join(root, f), "utf8"))) assert.ok(files.has(f) || veiled.has(f), f + " draws a shadow that Hyprland would frost: add its window to SHADOW_NAMESPACE_REGEX")
assert.match(HG.lua(0.41), /chameleon-blur"[^}]*\}, blur = true.*chameleon-blur-shadow"[^}]*\}, ignore_alpha = 0.41/, "the later rule moves the frost")
console.log(`blur-list-check: ${found.size} windows, all placed`)
