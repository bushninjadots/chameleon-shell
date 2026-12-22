#!/usr/bin/env node
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { skip } from "./check-env.mjs"

const cwd = fileURLToPath(new URL("..", import.meta.url))
const run = (name, env = process.env) => execFileSync("python3", ["tools/" + name + ".py"], { cwd, env, encoding: "utf8", timeout: 6000 })

function checkBinds(data, atLeast) {
    assert.equal(data.ok, true, data.error)
    assert.ok(Array.isArray(data.categories) && data.categories.length)
    assert.ok(Array.isArray(data.binds) && data.count > atLeast)
    assert.equal(data.count, data.binds.length)
    const unique = new Set()
    for (const bind of data.binds) {
        assert.ok(Array.isArray(bind.mods) && data.categories.includes(bind.category))
        assert.equal(bind.combo, [...bind.mods, bind.key].join(" + "))
        assert.ok(bind.description && bind.key)
        unique.add(JSON.stringify([bind.combo, bind.description]))
    }
    assert.equal(unique.size, data.count)
}
function checkActiveApp(app) {
    assert.equal(app, app.trim().toLowerCase() + "\n")
    assert.equal(app.split("\n").length, 2)
}

// 1. A stand-in hyprctl with known answers: runs on any machine
const dir = mkdtempSync(join(tmpdir(), "keybinds-check-"))
try {
    const rows = [
        { modmask: 64, key: "Return", dispatcher: "exec", arg: "kitty", description: "apps: Terminal" },
        { modmask: 64, key: "Return", dispatcher: "exec", arg: "kitty", description: "apps: Terminal" },   // duplicate: listed once
        { modmask: 65, key: "2", dispatcher: "movetoworkspace", arg: "2", description: "" },
        { modmask: 0, key: "", keycode: 121, dispatcher: "exec", arg: "mute", description: "" },
        { modmask: 0, key: "", keycode: 0, dispatcher: "", arg: "", description: "" }                       // empty: dropped
    ]
    writeFileSync(join(dir, "binds.json"), JSON.stringify(rows))
    writeFileSync(join(dir, "activewindow.json"), JSON.stringify({ class: "", initialClass: "  Zen  Browser " }))
    writeFileSync(join(dir, "hyprctl"), '#!/bin/sh\nexec cat "$(dirname "$0")/$1.json"\n')
    chmodSync(join(dir, "hyprctl"), 0o755)
    const env = { ...process.env, PATH: dir + ":" + process.env.PATH }
    const data = JSON.parse(run("hypr-binds", env))
    checkBinds(data, 0)
    assert.deepEqual(data.binds.map(b => [b.combo, b.category, b.description]), [
        ["SUPER + Return", "Apps", "Terminal"],
        ["SUPER + SHIFT + 2", "Workspaces", "movetoworkspace 2"],
        ["code:121", "Apps", "exec mute"]
    ])
    const app = run("active-app", env)
    checkActiveApp(app)
    assert.equal(app, "zen browser\n")
} finally {
    rmSync(dir, { recursive: true, force: true })
}

// 2. QML contracts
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

// 3. The shortcuts of the running session. Only a machine without Hyprland skips this; a session that cannot be read fails.
if (!process.env.HYPRLAND_INSTANCE_SIGNATURE) skip("live shortcuts: needs a running Hyprland session; the stand-in and QML cases passed")
const data = JSON.parse(run("hypr-binds"))
checkBinds(data, 20)
checkActiveApp(run("active-app"))
console.log("keybinds-check: " + data.count + " binds, " + data.categories.length + " categories, active app and 4 QML contracts passed")
