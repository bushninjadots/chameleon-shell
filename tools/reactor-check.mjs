#!/usr/bin/env node
// reactor-check — the Corner Reactor (modules/reactor/): ReactorGeom.js cases, then an offscreen smoke test that mounts
// ReactorContent in a FloatingWindow (PanelWindow has no backend offscreen, so CornerReactor itself is only parse-checked), pins and
// unpins it through ReactorState, follows the skin and corner from layout, and checks the refcounts it holds.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }

// ── pure helpers ──
{
    const src = readFileSync(join(root, "modules/reactor/ReactorGeom.js"), "utf8").replace(/^\.pragma library/m, "")
    const G = {}
    vm.runInNewContext(src + "\n;Object.assign(G, { corner, fmt, pad2, wrap360, ringFraction, tickRing, panelPath, hatchPath, lineAt, lineProgress, resample, kick, ringText, glyphs })", { G })
    const c = G.corner
    ok(c("bottom-left").left && !c("bottom-left").top, "corner bottom-left")
    ok(!c("bottom-right").left && !c("bottom-right").top, "corner bottom-right")
    ok(c("top-left").left && c("top-left").top, "corner top-left")
    ok(!c("tr").left && c("tr").top && c("tl").left && c("tl").top, "corner short forms")
    ok(c(undefined).left && !c(undefined).top, "corner default")
    ok(G.fmt(0) === "0:00" && G.fmt(65.9) === "1:05" && G.fmt(3725) === "1:02:05" && G.fmt(NaN) === "0:00", "fmt")
    ok(G.wrap360(-10) === 350 && G.wrap360(725) === 5, "wrap360")
    ok(Math.abs(G.ringFraction(0, -1)) < 1e-9 && Math.abs(G.ringFraction(1, 0) - 0.25) < 1e-9 && Math.abs(G.ringFraction(0, 1) - 0.5) < 1e-9, "ringFraction")
    const L = [{ t: 2, text: "a" }, { t: 6, text: "" }, { t: 10, text: "c" }]
    ok(G.lineAt(L, 0) === -1 && G.lineAt(L, 2) === 0 && G.lineAt(L, 7) === 1 && G.lineAt(L, 99) === 2 && G.lineAt([], 3) === -1, "lineAt")
    ok(G.lineProgress(L, 0, 2) === 0 && Math.abs(G.lineProgress(L, 0, 2 + 4 * 0.41) - 0.5) < 1e-9 && G.lineProgress(L, 0, 9) === 1 && G.lineProgress(L, -1, 1) === 0, "lineProgress")
    const r = G.resample([0, 1], 3)
    ok(r.length === 3 && r[0] === 0 && r[1] === 0.5 && r[2] === 1 && G.resample([], 4).every(v => v === 0), "resample")
    ok(G.kick([0.3, 0.6, 0.9, 1]) === 0.6 && G.kick([]) === 0, "kick")
    ok(G.ringText(["AUD.SYS", "", "Song"], 40).length === 40 && G.ringText(["AUD.SYS", "Song"], 40).startsWith("AUD.SYS // SONG // "), "ringText")
    ok((G.tickRing(100, 90, 72, 3, 6, 8).match(/M /g) || []).length === 72, "tickRing count")
    ok(/^M 0 18 L 18 0 .* Z$/.test(G.panelPath(560, 290)) && (G.hatchPath(560).match(/Z/g) || []).length === 7, "panel outline")
    ok(["play", "pause", "prev", "next", "shuffle", "loop"].every(k => G.glyphs[k] && G.glyphs[k].d), "glyphs")
    if (!failed) console.log("PASS reactor geometry")
}

// ── CornerReactor: PanelWindow cannot load offscreen; parse it and check its mask / anchors wiring ──
{
    const qmlformat = "/usr/lib/qt6/bin/qmlformat"
    const p = join(root, "modules/reactor/CornerReactor.qml")
    const r = spawnSync(qmlformat, [p], { encoding: "utf8" })
    ok(r.status === 0, "CornerReactor.qml parse: " + (r.stderr || "").slice(0, 300))
    const t = readFileSync(p, "utf8")
    ok(/mask: Region \{\s*item: content\.dialHit/.test(t) && /item: content\.panelHit/.test(t), "CornerReactor mask covers dial + panel only")
    ok(/WlrLayer\.Bottom/.test(t) && /exclusiveZone: 0/.test(t), "CornerReactor layer / exclusive zone")
}

// ── offscreen smoke ──
const dir = mkdtempSync(join(tmpdir(), "reactor-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.reactor

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: rx.implicitWidth; implicitHeight: rx.implicitHeight; visible: true
        color: "transparent"
        ReactorContent { id: rx; anchors.fill: parent; screenName: "TEST-1"; screenWidth: 1920; hoverEnabled: false }   // the offscreen pointer sits inside
    }
    property int stage: 0
    readonly property string shot: Quickshell.env("REACTOR_SHOT") || ""
    function grab(tag) { if (root.shot) rx.grabToImage(r => r.saveToFile(root.shot + "-" + tag + ".png")) }
    Timer {
        id: tick; interval: 700; running: true; repeat: true
        onTriggered: {
            const s = root.stage++
            if (s === 0) {
                if (!(rx.implicitWidth > 600 && rx.implicitHeight > 300 && rx.r0 === 75)) return root.fail("size " + rx.implicitWidth + "x" + rx.implicitHeight)
                if (MprisService.users < 1) return root.fail("mpris not held")
                if (rx.e !== 0 || rx.panelHit.width !== 0) return root.fail("not collapsed at start: e=" + rx.e + " hovered=" + rx.hovered + " pinned=" + rx.pinned)
                if (!(rx.dialHit.width > 140)) return root.fail("dial hit " + rx.dialHit.width)
                root.grab("collapsed")
            } else if (s === 1) {
                ShellState.set("layout", "skin", "cyber")
                ShellState.set("layout", "reactor.corner", "top-right")
                ReactorState.toggle("TEST-1")
            } else if (s === 2) {
                if (!rx.cyber || !rx.glow) return root.fail("cyber skin not followed")
                if (rx.atLeft || !rx.atTop) return root.fail("corner top-right not followed")
                if (!rx.pinned || Math.abs(rx.e - 1) > 0.02) return root.fail("pin did not unwind: e=" + rx.e)
                if (rx.panelHit.width !== rx.pw) return root.fail("panel hit " + rx.panelHit.width)
                if (LyricsService.users < 1) return root.fail("lyrics not held while open")
                if (!(rx.rr > rx.r0 * 1.15)) return root.fail("dial did not grow")
                root.grab("open-cyber-tr")
            } else if (s === 3) {
                ShellState.set("layout", "skin", "relay")
                ShellState.set("layout", "reactor.corner", "bottom-left")
            } else if (s === 4) {
                if (!rx.relay || rx.segW !== 2) return root.fail("relay skin not followed")
                root.grab("open-relay-bl")
            } else if (s === 5) {
                ReactorState.toggle("OTHER")                   // another screen: the pin moves away from this one
            } else if (s === 6) {
                if (rx.pinned) return root.fail("pin on another screen still unwinds this one")
                if (rx.e !== 0 || rx.panelHit.width !== 0) return root.fail("did not wind back: e=" + rx.e)
                if (LyricsService.users !== 0) return root.fail("lyrics still held: " + LyricsService.users)
                ShellState.set("layout", "skin", "none")
                ReactorState.toggle("TEST-1")
            } else if (s === 7) {
                if (rx.cyber || rx.relay || rx.glow) return root.fail("default skin")
                root.grab("open-none-bl")
            } else {
                ReactorState.unpin()
                console.log("CHECK_OK reactor")
                Qt.quit()
            }
        }
    }
}
`)
    const env = Object.assign({}, process.env, { REACTOR_SHOT: process.env.REACTOR_SHOT || "" }, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 30000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop)|ERROR|WARN scene:|qml:.*(Error|undefined)/i.test(l))
    const pass = out.includes("CHECK_OK reactor") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL reactor smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS reactor smoke")
    if (process.env.REACTOR_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
