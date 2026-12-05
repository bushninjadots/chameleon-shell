#!/usr/bin/env node
// pen-faultline-borders-check — modules/FaultlineBorders.qml: the Faultline look (barStyle AND skin "faultline") is
// borderless shell-wide (geometry.global.border, frame active / unfocused modes, Hyprland decoration.border_size) and
// every border comes back when it is switched off: by a part change (the exact values it replaced), by applying another
// preset (that preset's geometry wins, the Hyprland border is still restored), with no snapshot (factory defaults), and
// never over a value the user picked while Faultline was on. Also checks presets/faultline.json is borderless itself.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (name, cond, info) => { if (cond) console.log("PASS " + name); else { failed++; console.log("FAIL " + name, info === undefined ? "" : JSON.stringify(info, null, 1)) } }

const fp = JSON.parse(readFileSync(join(root, "presets/faultline.json"), "utf8"))
ok("faultline preset is borderless", fp.geometry.global.border === "none" && fp.geometry.frame.activeFrameMode === "none" && fp.geometry.frame.unfocusedFrameMode === "none", fp.geometry)
ok("faultline preset is the whole look", fp.layout.barStyle === "faultline" && fp.layout.skin === "faultline")
ok("PenSurfaces hosts FaultlineBorders", /\n\s*FaultlineBorders \{\}/.test(readFileSync(join(root, "modules/PenSurfaces.qml"), "utf8")))

const QML = "import QtQuick\nimport Quickshell\nimport qs.services\nimport qs.modules\n\nShellRoot {\n    id: root\n    function fail(m) { console.log(\"CHECK_FAIL \" + m); Qt.quit() }\n    FaultlineBorders { id: fb }\n    function g(p) { return fb.geo(p) }\n    function state() { return [g(\"global.border\"), g(\"frame.activeFrameMode\"), g(\"frame.unfocusedFrameMode\"), fb.hyprBorder()].join(\"/\") }\n    function look(on) { ShellState.set(\"layout\", \"skin\", on ? \"faultline\" : \"none\"); ShellState.set(\"layout\", \"barStyle\", on ? \"faultline\" : \"classic\") }\n    property int wait: 0\n    property var saved0: \"\"\n    // one step per timer tick: real edits arrive on separate event-loop turns (a preset is one synchronous call)\n    readonly property var steps: [\n        () => {   // 1. custom borders\n            ShellState.set(\"geometry\", \"global.border\", \"glow\")\n            ShellState.set(\"geometry\", \"frame.activeFrameMode\", \"double-bevel\")\n            ShellState.set(\"geometry\", \"frame.unfocusedFrameMode\", \"hairline\")\n            Hypr.setHyprOption(\"decoration.border_size\", 3)\n        },\n        () => { root.saved0 = root.state(); ShellState.set(\"layout\", \"barStyle\", \"faultline\") },\n        () => { if (root.state() !== root.saved0) return \"half the look (bar only) already went borderless: \" + root.state()\n                ShellState.set(\"layout\", \"skin\", \"faultline\") },\n        () => { if (root.state() !== \"none/none/none/0\") return \"look on: \" + root.state()\n                ShellState.set(\"layout\", \"skin\", \"none\") },\n        () => { if (root.state() !== root.saved0) return \"part change did not restore \" + root.saved0 + \", got \" + root.state()\n                ShellState.set(\"layout\", \"skin\", \"faultline\") },\n        () => { if (root.state() !== \"none/none/none/0\") return \"look on again: \" + root.state()\n                ShellState.set(\"geometry\", \"global.border\", \"accent\") },\n        () => { ShellState.set(\"layout\", \"barStyle\", \"classic\") },\n        () => { if (root.state() !== \"accent/double-bevel/hairline/3\") return \"user pick overwritten or not restored: \" + root.state()\n                root.look(true) },\n        () => { if (root.state() !== \"none/none/none/0\") return \"look on with a snapshot: \" + root.state()\n                ShellState.applyPreset(\"neon-noir\") },\n        () => { if (root.state() !== \"accent/glow/none/3\") return \"preset over a snapshot: the preset's geometry must win (unfocused none), Hyprland restored: \" + root.state()\n                ShellState.applyPreset(\"faultline\") },\n        () => { if (root.state() !== \"none/none/none/0\") return \"faultline preset: \" + root.state()\n                ShellState.applyPreset(\"neon-noir\") },\n        () => { if (root.state() !== \"accent/glow/none/3\") return \"neon-noir after faultline should keep its own accent/glow/none and restore Hyprland 3: \" + root.state()\n                root.look(true) },\n        () => { if (root.state() !== \"none/none/none/0\") return \"look on via parts: \" + root.state()\n                fb.saved = null; root.look(false) },\n        () => { const want = [ShellState.defaultOf(\"geometry\", \"global.border\"), ShellState.defaultOf(\"geometry\", \"frame.activeFrameMode\"), ShellState.defaultOf(\"geometry\", \"frame.unfocusedFrameMode\"), ShellState.defaultOf(\"hypr\", \"decoration.border_size\")].join(\"/\")\n                if (root.state() !== want) return \"default fallback: want \" + want + \", got \" + root.state() }\n    ]\n    property int si: 0\n    Timer {\n        interval: 60; running: true; repeat: true\n        onTriggered: {\n            if (!fb.started) { if (root.wait++ > 60) { stop(); root.fail(\"never started (state not ready)\") } return }\n            const err = root.steps[root.si]()\n            if (err) { stop(); root.fail(err); return }\n            if (++root.si >= root.steps.length) { stop(); console.log(\"CHECK_OK pen-faultline-borders\"); Qt.quit() }\n        }\n    }\n}\n"

const dir = mkdtempSync(join(tmpdir(), "pen-fl-borders-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), QML)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|qml)|ERROR|WARN scene:/i.test(l))
    ok("offscreen: on / part-change restore / user pick kept / preset restore / default fallback, zero warnings",
       out.includes("CHECK_OK pen-faultline-borders") && !out.includes("CHECK_FAIL") && bad.length === 0,
       { status: res.status, bad, tail: out.split("\n").filter(l => /CHECK|WARN|ERROR/.test(l)).slice(-15) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
