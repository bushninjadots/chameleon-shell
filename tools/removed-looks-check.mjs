#!/usr/bin/env node
// removed-looks-check — a saved setup that still names a removed bar (Faultline, Daybreak) starts on the normal bar with
// its own modules, colours, fonts and borders back (services/state/RemovedLooks.js, modules/RemovedLooksGuard.qml). First the
// plain rules in node, then the real thing offscreen: a saved Faultline setup at start, and one loaded while it runs.
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const load = (p, globals = {}) => {
    const ctx = vm.createContext(globals)
    vm.runInContext(readFileSync(join(root, p), "utf8").replace(/^\.(pragma|import).*$/gm, ""), ctx)
    return ctx
}
const plain = v => JSON.parse(JSON.stringify(v))
const RL = load("services/state/RemovedLooks.js", { H: load("services/state/StateHelpers.js") })

// what the shell saved while Faultline was on, over a bar with its own modules
const saved = {
    layout: {
        barStyle: "faultline", skin: "faultline", penBar: { edge: "left", height: 76, inset: 24 }, wallProcedural: "faultline", wallProceduralParams: { seed: 39 },
        bars: { top: { enabled: false, height: 34, left: ["workspaces"], center: ["clock"], right: ["volume", "battery"] } },
        inkwell: { enabled: true, place: "bottom-right", size: 154 },
        lookInkwell: { set: { enabled: true, place: "bottom-right", size: 154 }, was: { enabled: false, place: "bottom-left", size: 150 } },
        games: { away: true, placed: true }, radio: { enabled: true, away: true, placed: true }
    },
    geometry: { global: { border: "none", fill: "solid" }, frame: { activeFrameMode: "none", unfocusedFrameMode: "none" } },
    theme: { lockPalette: true, source: "static", tokens: { accentSignal: "#FF6542" }, fonts: { ui: "Inter" },
             restore: { source: "matugen", tokens: { accentSignal: "#123456" }, fonts: { ui: "Mine", display: "Mine", mono: "Mine" } } },
    hypr: { decoration: { border_size: 0 } }
}
const defs = { geometry: { global: { border: "hairline" }, frame: { activeFrameMode: "hairline", unfocusedFrameMode: "none" } } }
const edit = fn => { const s = plain(saved); fn(s); return s }
const run = s => { const before = JSON.stringify(s), p = RL.without(s, defs); assert.equal(JSON.stringify(s), before, "the saved setup is not written to"); return p && plain(p) }

let p = run(saved)
assert.deepEqual([p.layout.barStyle, p.layout.skin, p.layout.bars.top.enabled, p.layout.wallProcedural], ["classic", "none", true, ""])
assert.deepEqual(p.layout.bars.top.right, ["volume", "battery"], "your own modules stay")
assert.deepEqual([p.geometry.global.border, p.geometry.frame.activeFrameMode], ["hairline", "hairline"])
assert.ok(!("lockPalette" in p.theme) && !("fonts" in p.theme) && !("inkwell" in p.layout))
p = run(edit(s => { s.geometry.global.border = "glow"; s.theme.tokens.accentSignal = "#00FF00"; s.layout.wallProcedural = "koi" }))
assert.ok(p.geometry.global.border === "glow" && !p.theme && p.layout.wallProcedural === "koi", "what you picked yourself stays")
p = run(edit(s => { s.layout.barStyle = "relay" }))
assert.ok(p.layout.barStyle === "relay" && p.layout.skin === "none" && p.layout.bars.top.enabled === false && !p.geometry && !p.theme, "only the skin was used: the rest stays")
p = run(edit(s => { s.layout.barStyle = "daybreak"; s.layout.skin = "none" }))
assert.ok(p.layout.barStyle === "classic" && p.layout.bars.top.enabled === true)
assert.equal(run(edit(s => { s.layout.barStyle = "relay"; s.layout.skin = "relay" })), null)
console.log("removed looks, rules: ok")

const dir = mkdtempSync(join(tmpdir(), "removed-looks-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime")
    for (const d of [shellDir, runtimeDir, join(shellDir, "state")]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    for (const k of Object.keys(saved)) writeFileSync(join(shellDir, "state", k + ".json"), JSON.stringify(saved[k]))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules

ShellRoot {
    id: root
    RemovedLooksGuard {}
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function wrong(when) {
        const L = ShellState.layout, G = ShellState.geometry, T = ShellState.theme, t = L.bars.top
        const got = [L.barStyle, L.skin, t.enabled, L.wallProcedural, G.global.border !== "none", G.frame.activeFrameMode !== "none", T.lockPalette === true, T.source, T.fonts.ui, L.inkwell.enabled, Number(ShellState.get("hypr", "decoration.border_size")) > 0, t.center.join("+")].join(" ")
        const want = "classic none true  true true false matugen Mine false true clock+games+radio"
        return got === want ? "" : when + ": " + got + " | want " + want
    }
    property int waited: 0
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            if (!ShellState.allDomainsReady) { if (++root.waited > 80) { stop(); root.fail("state never ready") } return }
            stop(); again.start()
        }
    }
    Timer {
        id: again; interval: 300
        onTriggered: {
            const e = root.wrong("at start"); if (e) return root.fail(e)
            // an older saved setup, applied while the shell runs
            const L = ShellState.clone(ShellState.layout)
            L.barStyle = "faultline"; L.skin = "faultline"; L.bars.top.enabled = false
            const err = ShellState.applyPresetData({ layout: L }); if (err) return root.fail(err)
            last.start()
        }
    }
    Timer { id: last; interval: 300; onTriggered: { const e = root.wrong("later"); if (e) return root.fail(e); console.log("CHECK_OK removed-looks"); Qt.quit() } }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: join(dir, "xdg"), HOME: dir })
    for (const k of ["WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "HYPRLAND_INSTANCE_SIGNATURE"]) delete env[k]
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && /CHECK_FAIL|could not carry|WARN.*(TypeError|ReferenceError|is not a type|Binding loop)|ERROR/.test(l))
    assert.ok(out.includes("CHECK_OK removed-looks") && bad.length === 0, bad.join("\n") || out.slice(-3000))
    console.log("removed looks, saved setup: ok")
} finally { rmSync(dir, { recursive: true, force: true }) }
