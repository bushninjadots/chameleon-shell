#!/usr/bin/env node
// essentials-wave3-check — unit tests for ColorMath, AppDockLogic + offscreen QML smoke for Wave 3.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// ── 1. ColorMath.js ─────────────────────────────────────────────────────────────────────────────────
const CM = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/essentials/ColorMath.js"), "utf8"))
    + "\n;Object.assign(CM, { HASH, parseHex, toFormats, pushHistory })",
    { CM, String, Number, Array, Object, Math, parseInt }
)

const H = String.fromCharCode(35)
const p = CM.parseHex("ff4d29")
ok("parseHex normalizes lowercase hex without leading hash", p && p.hex === H + "FF4D29" && p.r === 255 && p.g === 77 && p.b === 41, p)
ok("parseHex rejects invalid input", CM.parseHex("not-a-color") === null)

const fmt = CM.toFormats(H + "FFFFFF")
ok("toFormats converts white across HEX/RGB/HSL/OKLCH with darkText",
    fmt.hex === H + "FFFFFF" && fmt.rgb === "rgb(255, 255, 255)" && fmt.hsl === "hsl(0, 0%, 100%)"
    && fmt.oklch.startsWith("oklch(100%") && fmt.darkText === true, fmt)

const blk = CM.toFormats("000000")
ok("toFormats sets darkText=false for dark colors", blk.darkText === false && blk.oklch === "oklch(0% 0.000 0)", blk)

let hist = []
for (let i = 10; i < 25; i++) hist = CM.pushHistory(hist, H + i + i + i, 12)
hist = CM.pushHistory(hist, H + "101010", 12)
ok("pushHistory dedupes and caps at 12", hist.length === 12 && hist[0] === H + "101010", hist)

// ── 2. AppDockLogic.js ──────────────────────────────────────────────────────────────────────────────
const ADL = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/essentials/AppDockLogic.js"), "utf8"))
    + "\n;Object.assign(ADL, { mergeItems, magnifyScale, classMatchesApp })",
    { ADL, String, Array, Object, Boolean, Math }
)

const merged = ADL.mergeItems(
    ["kitty", "zen"],
    [
        { address: "0x1", mapped: true, hidden: false, class: "kitty", focusHistoryID: 0 },
        { address: "0x2", mapped: true, hidden: false, class: "gimp", focusHistoryID: 1 },
        { address: "0x3", mapped: false, hidden: true, class: "hiddenapp", focusHistoryID: 2 }
    ],
    true
)
ok("mergeItems attaches running window & focused state to pins and appends unpinned running apps",
    merged.length === 3 && merged[0].running && merged[0].focused && !merged[1].running && !merged[2].pinned && merged[2].cls === "gimp",
    merged)

const pinsOnly = ADL.mergeItems(["kitty"], [{ address: "0x2", mapped: true, hidden: false, class: "gimp", focusHistoryID: 1 }], false)
ok("mergeItems hides unpinned running apps when showRunning=false", pinsOnly.length === 1)
ok("magnifyScale computes parabolic curve", ADL.magnifyScale(2, 2, true) > ADL.magnifyScale(1, 2, true) && ADL.magnifyScale(5, 2, true) === 1.0 && ADL.magnifyScale(2, 2, false) === 1.0)

// ── 3. Offscreen QML smoke ──────────────────────────────────────────────────────────────────────────
const dir = mkdtempSync(join(tmpdir(), "essentials-w3-"))
try {
    const shellDir = join(dir, "shell")
    const rt = join(dir, "rt")
    const st = join(dir, "st")
    mkdirSync(shellDir, { recursive: true })
    mkdirSync(rt, { recursive: true })
    mkdirSync(st, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) {
        symlinkSync(join(root, sub), join(shellDir, sub))
    }
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules
import qs.modules.bar

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    ColorPickModule { id: cpMod }
    EssentialsHost { id: host }

    Timer {
        interval: 250; running: true
        onTriggered: {
            if (cpMod.Accessible.role !== Accessible.Button) return root.fail("cpMod accessible missing")
            if (!ColorPickService.addSample("ff4d29")) return root.fail("addSample failed")
            for (let i = 0; i < 6; i++) Ui.pinSnip("/tmp/snip-" + i + ".png")
            if (Ui.pinnedSnips.length !== 4) return root.fail("pinSnip should cap at 4, got " + Ui.pinnedSnips.length)
            Ui.clearSnips()
            console.log("CHECK_OK")
            Qt.quit()
        }
    }
}
`)
    const env = Object.assign({}, process.env, {
        QT_QPA_PLATFORM: "offscreen",
        XDG_RUNTIME_DIR: rt,
        XDG_STATE_HOME: st,
        HOME: dir,
        QML_DISABLE_DISK_CACHE: "1"
    })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE

    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 15000 })
    ok("offscreen QML smoke loads ColorPickModule, ColorPickService, EssentialsHost & pinSnip cap",
        res.status === 0 && (res.stdout || "").includes("CHECK_OK"),
        { status: res.status, stdout: res.stdout, stderr: res.stderr })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log("essentials-wave3-check: " + pass + "/" + pass + " checks passed")
