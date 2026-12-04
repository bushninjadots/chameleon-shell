#!/usr/bin/env node
// pen-cyber-check — the Neon Noir HUD rail + CRT overlay (modules/cyber): pure rules in CyberMath.js through vm, then an
// offscreen smoke test that mounts CyberBarContent (wide + narrow) and CrtLayer in a FloatingWindow, opens and closes the
// telemetry deck, cycles the clock, and fails on any QML warning / TypeError / ReferenceError / "is not a type".
// Geometry: PenBar.resolve(layout, "cyber") (edges top/bottom, min/default/max thickness) and the content at 32 / 40 / 64 px
// on both edges (bottom: rail at the bottom, deck opening upward, mask anchored to the edge). Clicks: NET / CPU / VOL / PWR
// open the Control Hub (Ui.controlHubOpen + Ui.controlHubView) on the right panel.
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
const f = CM.fit(300, { net: 120, cpu: 100, vol: 60, msg: 50, clock: 90, ctrl: 50 }, ["net", "pwr", "cpu", "msg"], 4)
ok(f.dropped.net && f.dropped.cpu && !f.dropped.msg && !f.dropped.vol && f.used <= 300, "fit drops in order " + JSON.stringify(f))
ok(Object.keys(CM.fit(2000, { net: 120, cpu: 100 }, ["net"], 4).dropped).length === 0, "fit keeps all when wide")
ok(CM.fmtRate(512) === "512B" && CM.fmtRate(12700) === "12.4K" && CM.fmtRate(3.3e6) === "3.1M", "fmtRate")
ok(CM.decodeFrame("AB CD", 0, () => 0).charAt(2) === " " && CM.decodeFrame("AB CD", 1e6, Math.random) === "AB CD", "decodeFrame")
const d = new Date(2026, 0, 5, 9, 7, 3)
ok(JSON.stringify(CM.clockParts(0, d, 0)) === JSON.stringify({ t: "09:07", s: "03", d: "2026.005" }), "clock time")
ok(CM.clockParts(1, d, 3725).t === "01:02" && CM.clockParts(1, d, 3725).s === "05", "clock uptime")
ok(/^[0-9A-F]+$/.test(CM.clockParts(2, d, 0).t), "clock hex")
ok(CM.graphPath([0, 1], 10, 10, false) === "M0.0 8.0 L10.0 2.0", "graphPath " + CM.graphPath([0, 1], 10, 10, false))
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
            CrtLayer { id: crt; y: 520; width: 900; height: 180; intensity: 0.55; roll: true }
        }
        Timer {
            interval: 600; running: true
            onTriggered: {
                console.log("WIDTHS " + JSON.stringify(wide.debugWidths()))
                if (wide.fitRes.dropped.net) { root.fail("wide rail dropped NET (half " + wide.half + ", used " + wide.fitRes.used + ", " + JSON.stringify(wide.fitRes.dropped) + ")"); return }
                if (!narrow.fitRes.dropped.net) { root.fail("narrow rail kept NET (half " + narrow.half + ")"); return }
                if (narrow.titleRoom >= wide.titleRoom) { root.fail("title room not reduced on narrow"); return }
                if (!wide.log.events.some(e => e.msg === "HUD RAIL ONLINE")) { root.fail("boot not logged: " + JSON.stringify(wide.log.events)); return }
                // thickness + edge geometry
                for (const [b, t, bot] of [[thin, 32, false], [wide, 40, false], [fat, 64, true], [low, 40, true]]) {
                    if (b.implicitHeight !== t + b.deckH + 24) { root.fail("implicitHeight at " + t + ": " + b.implicitHeight); return }
                    const ry = bot ? b.height - t : 0
                    if (b.railY !== ry) { root.fail("railY at " + t + (bot ? " bottom" : " top") + ": " + b.railY); return }
                    if (b.hitArea.height !== t || b.hitArea.y !== ry) { root.fail("closed mask at " + t + ": y " + b.hitArea.y + " h " + b.hitArea.height); return }
                }
                // click routing: every telemetry readout opens its Control Hub panel
                Ui.controlHubOpen = false
                const routes = [["net", "wifi"], ["cpu", "system"], ["vol", "audio"], ["pwr", ""]]
                for (const [k, view] of routes) {
                    const m = wide.modFor(k)
                    if (!m) { root.fail("no module " + k); return }
                    if (k === "vol") m.openMixer(); else m.activated()
                    if (!Ui.controlHubOpen || Ui.controlHubView !== view) { root.fail(k + " opened hub " + Ui.controlHubOpen + " / '" + Ui.controlHubView + "', want '" + view + "'"); return }
                    if (k !== "vol" && !m.interactive) { root.fail(k + " is not keyboard reachable"); return }
                    if (!/open/i.test(m.label || m.Accessible.name)) { root.fail(k + " accessible name does not say what opens: " + (m.label || m.Accessible.name)); return }
                }
                if (!wide.modFor("vol").activeFocusOnTab || !/mixer/.test(wide.modFor("vol").Accessible.name)) { root.fail("volume dial not reachable / unnamed"); return }
                Ui.openHub("")                                   // same view again closes
                if (Ui.controlHubOpen) { root.fail("openHub same view did not close"); return }
                wide.setDeck(true)
                low.setDeck(true)
                step2.start()
            }
        }
        Timer {
            id: step2; interval: 1500
            onTriggered: {
                if (wide.deckT < 0.99) { root.fail("deck did not open: " + wide.deckT); return }
                if (wide.hitArea.height < wide.thick + 150) { root.fail("mask did not grow with the deck"); return }
                if (low.deckT < 0.99 || low.hitArea.y + low.hitArea.height !== low.height || low.hitArea.y > low.railY - 150) { root.fail("bottom deck did not open upward: y " + low.hitArea.y + " h " + low.hitArea.height); return }
                low.setDeck(false)
                if ("${process.env.PEN_CYBER_SHOT || ""}") stage.grabToImage(r => r.saveToFile("${process.env.PEN_CYBER_SHOT || ""}"))
                wide.setDeck(false)
                step3.start()
            }
        }
        Timer {
            id: step3; interval: 1500
            onTriggered: {
                if (wide.deckT > 0.01) { root.fail("deck did not close: " + wide.deckT); return }
                if (wide.hitArea.height !== wide.thick) { root.fail("mask did not shrink"); return }
                if (low.hitArea.height !== low.thick || low.hitArea.y !== low.railY) { root.fail("bottom mask did not shrink"); return }
                console.log("CHECK_OK pen-cyber")
                Qt.quit()
            }
        }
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
