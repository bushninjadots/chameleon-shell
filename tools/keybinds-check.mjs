#!/usr/bin/env node
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"

const cwd = fileURLToPath(new URL("..", import.meta.url))
const run = name => execFileSync("python3", ["tools/" + name + ".py"], { cwd, encoding: "utf8", timeout: 6000 })
const data = JSON.parse(run("hypr-binds"))
assert.equal(data.ok, true, data.error)
assert.ok(Array.isArray(data.categories) && data.categories.length)
assert.ok(Array.isArray(data.binds) && data.count > 20)
assert.equal(data.count, data.binds.length)
const unique = new Set()
for (const bind of data.binds) {
    assert.ok(Array.isArray(bind.mods) && data.categories.includes(bind.category))
    assert.equal(bind.combo, [...bind.mods, bind.key].join(" + "))
    assert.ok(bind.description && bind.key)
    unique.add(JSON.stringify([bind.combo, bind.description]))
}
assert.equal(unique.size, data.count)
const app = run("active-app")
assert.equal(app, app.trim().toLowerCase() + "\n")
assert.equal(app.split("\n").length, 2)
for (const [file, limit] of [
    ["services/KeybindsService.qml", 120],
    ["modules/essentials/KeybindsSheet.qml", 250],
    ["services/SystemActivityService.qml", 230],
    ["modules/EssentialsHost.qml", 350]
]) {
    const src = readFileSync(cwd + file, "utf8")
    assert.ok(src.trimEnd().split("\n").length <= limit, file)
    for (const pattern of [/["']#[\da-f]{3,8}["']/i, /font\.pixelSize\s*:\s*\d/, /\bpixelSize\s*:\s*\d/,
        /\b(?:ba|z)?sh(?:["']\s*,\s*["']|\s+)-c/, /JSON\.parse\s*\(\s*JSON\.stringify/, /hyprctl/])
        assert.doesNotMatch(src, pattern, file)
}
console.log("keybinds-check: " + data.count + " binds, " + data.categories.length + " categories, active app and 4 QML contracts passed")
