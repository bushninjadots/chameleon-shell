#!/usr/bin/env node
// pen-cyber-check — the Neon Noir HUD rail (modules/cyber): pure rules in CyberMath.js through vm, then an
// offscreen smoke test that mounts CyberBarContent (wide + narrow) in a FloatingWindow, checks the trimmed rail
// (sigil, sectors, letter-flip title, glitch clock, CTRL; no readouts, no telemetry deck), cycles the clock, and fails on
// any QML warning / TypeError / ReferenceError / "is not a type".
// Geometry: PenBar.resolve(layout, "cyber") (edges top/bottom, min/default/max thickness) and the content at 32 / 40 / 64 px
// on both edges (bottom: rail at the bottom, mask anchored to the edge).
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }

// ---- pure rules ----
const src = readFileSync(join(root, "modules/cyber/CyberMath.js"), "utf8").replace(/^\.pragma library\s*/, "")
const ctx = { Qt: { rgba: (r, g, b, a) => ({ r, g, b, a }) }, Math, String, Number, Object, Date }
vm.createContext(ctx); vm.runInContext(src, ctx)
const CM = ctx
const p0 = CM.framePaths(1000, 40, 0), p1 = CM.framePaths(1000, 40, 200)
ok(p0.socket === "" && p1.socket.startsWith("M406 53"), "framePaths socket")
ok(p0.fill.startsWith("M0 0 H1000 V26 L986 40") && p0.fill.endsWith("Z"), "framePaths fill " + p0.fill)
ok(Math.abs(p0.edgeLength - (1000 - 28 + 28 * Math.SQRT2)) < 0.01, "edge length")
ok(CM.fit === undefined && CM.fmtRate === undefined && CM.graphPath === undefined && CM.pushHist === undefined, "readout / deck helpers removed")
ok(CM.decodeFrame("AB CD", 0, () => 0).charAt(2) === " " && CM.decodeFrame("AB CD", 1e6, Math.random) === "AB CD", "decodeFrame")
const d = new Date(2026, 0, 5, 9, 7, 3)
ok(JSON.stringify(CM.clockParts(0, d, 0)) === JSON.stringify({ t: "09:07", s: "03", d: "2026.005" }), "clock time")
ok(CM.clockParts(1, d, 3725).t === "01:02" && CM.clockParts(1, d, 3725).s === "05", "clock uptime")
ok(/^[0-9A-F]+$/.test(CM.clockParts(2, d, 0).t), "clock hex")
// PenBar contract for the cyber look
const pbSrc = readFileSync(join(root, "modules/PenBar.js"), "utf8").replace(/^\.pragma library\s*/, "")
const pb = { Math, Number, isFinite }
vm.createContext(pb); vm.runInContext(pbSrc, pb)
const rs = (penBar) => pb.resolve({ penBar }, "cyber")
ok(rs(undefined).edge === "top" && rs(undefined).height === 40 && rs(undefined).inset === 0 && rs(undefined).length === 1, "cyber defaults " + JSON.stringify(rs(undefined)))
ok(rs({ edge: "bottom" }).edge === "bottom", "cyber bottom edge")
ok(rs({ edge: "left" }).edge === "top" && rs({ edge: "right" }).edge === "top", "cyber has no side edges")
ok(rs({ height: 1 }).height === 32 && rs({ height: 999 }).height === 64, "cyber thickness clamps to 32..64")
ok(rs({ length: 0.1 }).length === 0.3 && rs({ inset: 12 }).inset === 12, "cyber length / inset")
console.log(failed ? "FAIL pen-cyber rules" : "PASS pen-cyber rules")

// ---- offscreen smoke ----
const dir = mkdtempSync(join(tmpdir(), "pen-cyber-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const dd of [shellDir, runtimeDir, stateDir]) mkdirSync(dd, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.cyber

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 700; visible: true
        Item {
            id: stage
            anchors.fill: parent
            Rectangle { anchors.fill: parent; color: Theme.surface }
            CyberBarContent { id: wide; width: 1920; height: implicitHeight; screen: null; active: true }
            CyberBarContent { id: narrow; y: 300; width: 760; height: implicitHeight; screen: null; active: true }
            CyberBarContent { id: thin; x: 1000; y: 300; width: 900; height: implicitHeight; thick: 32; screen: null; active: true }
            CyberBarContent { id: fat; x: 1000; y: 300; width: 900; height: implicitHeight; thick: 64; atBottom: true; screen: null; active: true }
            CyberBarContent { id: low; y: 300; width: 900; height: implicitHeight; atBottom: true; screen: null; active: true }
            Rectangle { y: 520; width: 900; height: 180; color: Theme.textSecondary }
        }
        Timer {
            interval: 600; running: true
            onTriggered: {
                if (narrow.titleRoom >= wide.titleRoom) { root.fail("title room not reduced on narrow"); return }
                for (const gone of ["deckOpen", "setDeck", "modFor", "fitRes", "log", "deckH"]) if (wide[gone] !== undefined) { root.fail("removed rail API still present: " + gone); return }
                let names = []
                const walk = it => { for (const c of it.children) { if (c.bootIndex !== undefined && c.label) names.push(c.label); walk(c) } }
                walk(wide)
                if (names.length !== 5 || !names.some(n => /^Launcher/.test(n)) || !names.some(n => /^Workspaces/.test(n)) || !names.some(n => /^Focused window/.test(n)) || !names.some(n => /^Clock/.test(n)) || !names.some(n => /settings/.test(n))) { root.fail("rail modules " + JSON.stringify(names)); return }
                // thickness + edge geometry: the mask is the rail
                for (const [b, t, bot] of [[thin, 32, false], [wide, 40, false], [fat, 64, true], [low, 40, true]]) {
                    if (b.implicitHeight !== t + 24) { root.fail("implicitHeight at " + t + ": " + b.implicitHeight); return }
                    const ry = bot ? b.height - t : 0
                    if (b.railY !== ry) { root.fail("railY at " + t + (bot ? " bottom" : " top") + ": " + b.railY); return }
                    if (b.hitArea.height !== t || b.hitArea.y !== ry) { root.fail("mask at " + t + ": y " + b.hitArea.y + " h " + b.hitArea.height); return }
                }
                step2.start()
            }
        }
        Timer {
            id: step2; interval: 900
            onTriggered: {
                let clockMod = null
                const walk = it => { for (const c of it.children) { if (c.bootIndex !== undefined && /^Clock/.test(c.label || "")) clockMod = c; walk(c) } }
                walk(wide)
                const before = clockMod.label
                clockMod.activated()
                if (clockMod.label === before) { root.fail("clock did not change mode: " + before); return }
                if ("${process.env.PEN_CYBER_SHOT || ""}") stage.grabToImage(r => r.saveToFile("${process.env.PEN_CYBER_SHOT || ""}"))
                done.start()
            }
        }
        Timer { id: done; interval: 400; onTriggered: { console.log("CHECK_OK pen-cyber"); Qt.quit() } }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:|qml:.*Error/i.test(l))
    const pass = out.includes("CHECK_OK pen-cyber") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL pen-cyber smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-25) }, null, 1)) }
    else console.log("PASS pen-cyber smoke")
    if (process.env.PEN_CYBER_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
