#!/usr/bin/env node
import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import { chmodSync, existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { skip } from "./check-env.mjs"

const cwd = fileURLToPath(new URL("..", import.meta.url))
const run = (name, env = process.env) => execFileSync("python3", ["tools/" + name + ".py"], { cwd, env, encoding: "utf8", timeout: 6000 })

// the Command Deck's rows for them (tools/deck-scan.py keys())
const keys = (env = process.env) => JSON.parse(execFileSync("python3", ["-c",
    "import json, runpy; print(json.dumps(runpy.run_path('tools/deck-scan.py')['keys']()))"], { cwd, env, encoding: "utf8", timeout: 6000 }))
function checkBinds(rows, atLeast) {
    assert.ok(Array.isArray(rows) && rows.length > atLeast)
    for (const row of rows) assert.ok(row.keys.length && row.keys.every(Boolean) && row.group.startsWith("KEYS // ") && (row.name || row.blurb), JSON.stringify(row))
    assert.equal(new Set(rows.map(r => r.id)).size, rows.length)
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
        { modmask: 64, key: "Left", dispatcher: "workspace", arg: "-1", description: "" },
        { modmask: 64, key: "Right", dispatcher: "workspace", arg: "+1", description: "" },
        { modmask: 64, key: "slash", dispatcher: "exec", arg: "x", description: "windows: Shortcuts" },
        { modmask: 64, key: "Q", dispatcher: "killactive", arg: "", description: "windows: Close" },
        { modmask: 0, key: "", keycode: 0, dispatcher: "", arg: "", description: "" }                       // empty: dropped
    ]
    writeFileSync(join(dir, "binds.json"), JSON.stringify(rows))
    writeFileSync(join(dir, "activewindow.json"), JSON.stringify({ class: "", initialClass: "  Zen  Browser " }))
    writeFileSync(join(dir, "hyprctl"), '#!/bin/sh\nexec cat "$(dirname "$0")/$1.json"\n')
    chmodSync(join(dir, "hyprctl"), 0o755)
    const env = { ...process.env, PATH: dir + ":" + process.env.PATH }
    const rows2 = keys(env)
    checkBinds(rows2, 0)
    assert.deepEqual(rows2.map(r => [r.keys.join(), r.group, r.name, r.runnable]), [
        ["SUPER+ENTER", "KEYS // APPS", "Terminal", true],
        ["SUPER+/", "KEYS // WINDOWS", "Shortcuts", true],
        ["SUPER+Q", "KEYS // WINDOWS", "Close", true],
        ["SUPER+SHIFT+2", "KEYS // NO DESCRIPTION", "movetoworkspace 2", false],      // no description: listed, but Enter cannot run it
        ["CODE:121", "KEYS // NO DESCRIPTION", "exec mute", false],
        ["SUPER+LEFT", "KEYS // NO DESCRIPTION", "workspace -1", false],
        ["SUPER+RIGHT", "KEYS // NO DESCRIPTION", "workspace +1", false]
    ])
    const app = run("active-app", env)
    checkActiveApp(app)
    assert.equal(app, "zen browser\n")
} finally {
    rmSync(dir, { recursive: true, force: true })
}

// 2. QML contracts
for (const [file, limit] of [
    ["services/SystemActivityService.qml", 230],
    ["modules/EssentialsHost.qml", 350]
]) {
    const src = readFileSync(cwd + file, "utf8")
    assert.ok(src.trimEnd().split("\n").length <= limit, file)
    for (const pattern of [/["']#[\da-f]{3,8}["']/i, /font\.pixelSize\s*:\s*\d/, /\bpixelSize\s*:\s*\d/,
        /\b(?:ba|z)?sh(?:["']\s*,\s*["']|\s+)-c/, /JSON\.parse\s*\(\s*JSON\.stringify/, /hyprctl/])
        assert.doesNotMatch(src, pattern, file)
}

// the drawn keyboard has a cap for every sign the list writes
const signs = execFileSync("python3", ["-c", "import runpy; print(''.join(v for v in runpy.run_path('tools/deck-scan.py')['KEYMAP'].values() if len(v) == 1))"], { cwd, encoding: "utf8" }).trim()
const caps = readFileSync(cwd + "modules/deck/DeckKeyMap.qml", "utf8")
assert.ok(signs.length === 11 && [...signs].every(c => caps.includes("[" + JSON.stringify(c) + ", 1")), signs)

// the Command Deck is the one place for shortcuts; the old bind (essentials keybinds) and the launcher open it there
assert.ok(!existsSync(cwd + "modules/essentials/KeybindsSheet.qml"))
assert.match(readFileSync(cwd + "modules/EssentialsHost.qml", "utf8"), /function keybinds\(\): void { Ui\.openDeck\("KEYS", ""\) }/)

// 3. The shortcuts of the running session. Only a machine without Hyprland skips this; a session that cannot be read fails.
if (!process.env.HYPRLAND_INSTANCE_SIGNATURE) skip("live shortcuts: needs a running Hyprland session; the stand-in and QML cases passed")
const live = keys()
checkBinds(live, 20)
checkActiveApp(run("active-app"))
console.log("keybinds-check: " + live.length + " shortcuts, active app and 2 QML contracts passed")
