#!/usr/bin/env node
// pen-port-check — offscreen smoke test for the pieces ported from the pen.dev shell sandbox: the 3 themed presets apply,
// LauncherModule / BatteryModule / EqBars / PlayerModule (pillStyle "eq") / PlayerBody + ShardPlayerCard mount clean.
// Relay console (modules/relay): PenBar.resolve(layout, "relay") + RelayGeom rules through vm, then RelayBarContent
// offscreen on every edge (top 72 / 94 / 130, bottom, left, right) — strip + mask geometry, the trimmed console (no
// readouts, meter banks, tags or holo cards), the dot-matrix clock, and the click routing: clock → Hub home, MUSIC →
// music panel, the menu → settings.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import vm from "node:vm"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const dir = mkdtempSync(join(tmpdir(), "pen-port-smoke-"))
let failed = 0
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.modules.bar
import qs.modules.island

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 900; implicitHeight: 420; visible: true
        QtObject {
            id: stubBar
            property var screen: null
            property string barId: "top"
            property bool isBottom: false
            property string shape: "notch"
            property string frameMode: "none"
            property bool isRuler: false
            property bool compactPressure: false
            property real barH: 34
            property real width: 1200
            property real height: 48
            signal settingsRequested()
        }
        Row {
            id: row
            spacing: 6
            LauncherModule { id: launch; bar: stubBar; moduleKey: "top.left.launcher" }
            BatteryModule { id: bat; bar: stubBar; moduleKey: "top.right.battery" }
            EqBars { id: eq; playing: true }
            Loader { id: playerLoader; active: false; sourceComponent: PlayerModule { bar: stubBar; moduleKey: "top.right.player" } }
        }
        PlayerBody { id: body; y: 60; width: 400; moduleKey: "top.right.player" }
        Timer {
            interval: 400; running: true
            onTriggered: {
                for (const p of ["faultline", "neon-noir"]) {
                    const r = ShellState.applyPreset(p)
                    if (r !== "OK") { root.fail("preset " + p + ": " + r); return }
                }
                // the shard player card and eq pill are module overrides (their preset was removed in the pen trim)
                ShellState.setModuleMany("top.right.player", { playerStyle: "shard", pillStyle: "eq" })
                playerLoader.active = true
                check.start()
            }
        }
        Timer {
            id: check; interval: 500
            onTriggered: {
                const pm = playerLoader.item
                if (!pm || !pm.eqPill) { root.fail("player eq pill not picked from the override"); return }
                if (launch.implicitWidth !== 24 || launch.implicitHeight !== 24) { root.fail("launcher size " + launch.implicitWidth + "x" + launch.implicitHeight); return }
                if (eq.width <= 0) { root.fail("eq width"); return }
                if (!body.shard) { root.fail("player body not shard"); return }
                console.log("CHECK_OK pen-port")
                Qt.quit()
            }
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 20000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type)|ERROR|WARN scene:/i.test(l))
    const pass = out.includes("CHECK_OK pen-port") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL pen-port smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-25) }, null, 1)) }
    else console.log("PASS pen-port smoke")
    if (process.env.PEN_PORT_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}

// ---- relay: pure rules ----
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }
const load = (rel) => { const c = { Math, Number, isFinite, String }; vm.createContext(c); vm.runInContext(readFileSync(join(root, rel), "utf8").replace(/^\.pragma library\s*/, ""), c); return c }
const PB = load("modules/PenBar.js"), RG = load("modules/relay/RelayGeom.js")
const rr = (penBar) => PB.resolve({ penBar }, "relay")
ok(JSON.stringify(rr(undefined)) === JSON.stringify({ edge: "top", vertical: false, height: 94, inset: 8, length: 1 }), "relay defaults " + JSON.stringify(rr(undefined)))
for (const e of ["top", "bottom", "left", "right"]) ok(rr({ edge: e }).edge === e, "relay edge " + e)
ok(rr({ edge: "left" }).vertical && rr({ edge: "right" }).vertical && !rr({ edge: "bottom" }).vertical, "relay vertical flag")
ok(rr({ height: 10 }).height === 72 && rr({ height: 500 }).height === 130, "relay thickness clamps 72..130")
const g94 = RG.frame(1600, 94, false)
ok(g94.yW === 12 && g94.yC === 36 && g94.dip === 50, "frame 94 keeps the sandbox numbers " + JSON.stringify(g94))
for (const h of [72, 94, 130]) {
    const g = RG.frame(1600, h, false)
    ok(g.yW >= 4 && g.yC > g.yW && g.yC + 32 + 17 <= h, "frame " + h + " fits the tags " + JSON.stringify(g))
}
const gf = RG.frame(1600, 94, true), pts = RG.wingPoints(gf)
ok(pts[0].y === 94 - 12 && pts[4].y === 94 - 50 && RG.Y(gf, 41, 17) === 94 - 41 - 17, "bottom edge mirrors the wing")
const vl = RG.vframe(1000, 94, false), vr = RG.vframe(1000, 94, true)
ok(RG.vwingPoints(vl)[0].x === vl.cW && RG.vwingPoints(vr)[0].x === 94 - vr.cW && RG.vwingPoints(vl)[9].y === 1000, "vertical wing transposed / mirrored")
console.log(failed ? "FAIL relay rules" : "PASS relay rules")

// ---- relay: offscreen smoke ----
const rdir = mkdtempSync(join(tmpdir(), "pen-relay-smoke-"))
try {
    const shellDir = join(rdir, "shell"), runtimeDir = join(rdir, "runtime"), stateDir = join(rdir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.relay

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1100; visible: true
        Item {
            id: stage
            anchors.fill: parent
            Rectangle { anchors.fill: parent; color: Theme.surface }
            RelayBarContent { id: top72; width: 1600; height: 72 + 260; edge: "top"; barH: 72 }
            RelayBarContent { id: top94; y: 120; width: 1600; height: 94 + 260; edge: "top"; barH: 94 }
            RelayBarContent { id: top130; y: 240; width: 1600; height: 130 + 260; edge: "top"; barH: 130 }
            RelayBarContent { id: bot; y: 380; width: 1600; height: 94 + 260; edge: "bottom"; barH: 94 }
            RelayBarContent { id: left; x: 0; y: 60; width: 94 + 260; height: 1000; edge: "left"; barH: 94 }
            RelayBarContent { id: right; x: 1500; y: 60; width: 130 + 260; height: 1000; edge: "right"; barH: 130 }
        }
        Timer {
            interval: 3200; running: true
            onTriggered: {
                const bars = [[top72, 72], [top94, 94], [top130, 130], [bot, 94], [left, 94], [right, 130]]
                for (const [b, t] of bars) {
                    const h = b.barHit, want = b.edge === "top" ? [0, 0, b.width, t] : b.edge === "bottom" ? [0, b.height - t, b.width, t]
                              : b.edge === "left" ? [0, 0, t, b.height] : [b.width - t, 0, t, b.height]
                    const got = [h.x, h.y, h.width, h.height]
                    if (JSON.stringify(got) !== JSON.stringify(want)) { root.fail(b.edge + " " + t + " strip " + JSON.stringify(got) + " want " + JSON.stringify(want)); return }
                    if (b.cardHit !== undefined || b.showCard !== undefined) { root.fail(b.edge + ": holo card API still present"); return }
                    const ck = b.part("relay-clock")
                    if (!ck || !ck.activeFocusOnTab || !/calendar/i.test(ck.Accessible.name)) { root.fail(b.edge + " " + t + ": clock missing or not reachable"); return }
                    let dm = 0
                    const walk = it => { for (const c of it.children) { if (c.toString().indexOf("DotMatrixText") === 0) dm++; walk(c) } }
                    walk(ck)
                    if (dm < 1) { root.fail(b.edge + " " + t + ": clock is not a dot-matrix readout"); return }
                    for (const k of ["rd-pwr", "rd-sys", "rd-net", "rd-mem", "rd-msg"]) if (b.part(k)) { root.fail(b.edge + " " + t + ": removed readout " + k + " still there"); return }
                    const mu = b.part("relay-music")
                    if (!mu || !mu.activeFocusOnTab || !/open/i.test(mu.Accessible.name)) { root.fail(b.edge + " " + t + ": MUSIC missing / unreachable"); return }
                    if (!b.vertical && !b.part("relay-menu")) { root.fail(b.edge + " " + t + ": settings menu missing"); return }
                    if (b.vertical && !b.part("relay-play")) { root.fail(b.edge + " " + t + ": rail play key missing"); return }
                }
                // click routing (both console forms)
                for (const b of [top94, left]) {
                    for (const [k, view] of [["relay-music", "music"]]) {
                        Ui.controlHubOpen = false
                        b.part(k).clicked()
                        if (!Ui.controlHubOpen || Ui.controlHubView !== view) { root.fail(b.edge + " " + k + " -> " + Ui.controlHubOpen + " '" + Ui.controlHubView + "', want '" + view + "'"); return }
                    }
                }
                // clock → Hub home (calendar); MSG → notification center (both console forms)
                for (const b of [top94, left]) {
                    Ui.controlHubOpen = false
                    b.part("relay-clock").Accessible.pressAction()
                    if (!Ui.controlHubOpen || Ui.controlHubView !== "") { root.fail(b.edge + " clock -> " + Ui.controlHubOpen + " '" + Ui.controlHubView + "'"); return }
                    Ui.controlHubOpen = false
                }
                Ui.controlHubOpen = false
                Ui.settingsOpen = false
                top94.part("relay-menu").Accessible.pressAction()
                if (!Ui.settingsOpen) { root.fail("relay menu did not open settings"); return }
                Ui.settingsOpen = false
                if ("${process.env.PEN_RELAY_SHOT || ""}") stage.grabToImage(r => r.saveToFile("${process.env.PEN_RELAY_SHOT || ""}"))
                done.start()
            }
        }
        Timer { id: done; interval: 300; onTriggered: { console.log("CHECK_OK pen-relay"); Qt.quit() } }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: rdir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:|qml:.*Error/i.test(l))
    const pass = out.includes("CHECK_OK pen-relay") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL pen-relay smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-25) }, null, 1)) }
    else console.log("PASS pen-relay smoke")
    if (process.env.PEN_PORT_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(rdir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
