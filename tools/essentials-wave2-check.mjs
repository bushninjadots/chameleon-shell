#!/usr/bin/env node
// essentials-wave2-check — unit tests for ProcessParse, AltTabLogic, DisplayParse + offscreen QML smoke.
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

// ── 1. ProcessParse.js ──────────────────────────────────────────────────────────────────────────────
const PP = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/procs/ProcessParse.js"), "utf8"))
    + "\n;Object.assign(PP, { parseProcesses, filterAndSort, canKill, formatMiB })",
    { PP, JSON, String, Number, Array, Object, Boolean, Math, parseInt, parseFloat, isFinite }
)

const procs = PP.parseProcesses([
    "1\t0\t0.1\t0.1\t10240\tSs\tsystemd\t/sbin/init",
    "1200\t944\t14.5\t4.0\t2097152\tSl\tzen-bin\t/usr/lib/zen/zen-bin",
    "900\t944\t35.2\t1.2\t262144\tR\tkitty\tkitty --single-instance"
].join("\n"))
ok("parseProcesses parses TSV rows accurately", procs.length === 3 && procs[1].pid === 1200 && procs[2].cpu === 35.2, procs)
ok("filterAndSort cpu places kitty first", PP.filterAndSort(procs, "", "cpu")[0].comm === "kitty")
ok("filterAndSort mem places zen-bin first", PP.filterAndSort(procs, "", "mem")[0].comm === "zen-bin")
ok("filterAndSort query matches cmdline or PID", PP.filterAndSort(procs, "single", "cpu").length === 1 && PP.filterAndSort(procs, "1200", "cpu")[0].comm === "zen-bin")
ok("canKill guards PID <= 1 and selfPid", PP.canKill(1, 1200) === false && PP.canKill(1200, 1200) === false && PP.canKill(900, 1200) === true)
ok("formatMiB formats MB and GB cleanly", PP.formatMiB(256) === "256 MB" && PP.formatMiB(2048) === "2.0 GB")

// ── 2. AltTabLogic.js ───────────────────────────────────────────────────────────────────────────────
const ATL = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/essentials/AltTabLogic.js"), "utf8"))
    + "\n;Object.assign(ATL, { buildList, nextIndex, initialIndex })",
    { ATL, JSON, String, Number, Array, Object, Boolean, isFinite }
)

const clients = [
    { address: "0x1", mapped: true, hidden: false, class: "kitty", title: "term", workspace: { id: 2, name: "2" }, focusHistoryID: 2 },
    { address: "0x2", mapped: true, hidden: false, class: "zen", title: "docs", workspace: { id: 1, name: "1" }, focusHistoryID: 0 },
    { address: "0x3", mapped: true, hidden: false, class: "code", title: "editor", workspace: { id: 1, name: "1" }, focusHistoryID: 1 },
    { address: "0x4", mapped: false, hidden: true, class: "ghost", title: "hidden", workspace: { id: 1, name: "1" }, focusHistoryID: 3 }
]
const mru = ATL.buildList(clients, 1, false)
ok("buildList sorts MRU ascending and excludes unmapped/hidden", mru.length === 3 && mru[0].address === "0x2" && mru[1].address === "0x3", mru)
const wsOnly = ATL.buildList(clients, 1, true)
ok("buildList filters to current workspace when enabled", wsOnly.length === 2, wsOnly)
ok("initialIndex selects previous window (1) when >=2 open", ATL.initialIndex(3) === 1 && ATL.initialIndex(1) === 0 && ATL.initialIndex(0) === -1)
ok("nextIndex wraps cyclically forward & backward", ATL.nextIndex(2, 1, 3) === 0 && ATL.nextIndex(0, -1, 3) === 2)

// ── 3. DisplayParse.js ──────────────────────────────────────────────────────────────────────────────
const DP = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/display/DisplayParse.js"), "utf8"))
    + "\n;Object.assign(DP, { parseMonitors, snapshotSpecs, presetSpecs, modeSpec })",
    { DP, JSON, String, Number, Array, Object, Boolean, RegExp, Math, parseInt, parseFloat }
)

const mons = DP.parseMonitors(JSON.stringify([
    {
        id: 0, name: "eDP-1", model: "Built-in", width: 1920, height: 1080, refreshRate: 120, scale: 1, x: 0, y: 0,
        disabled: false, focused: true, mirrorOf: "none",
        availableModes: ["1920x1080@120.00Hz", "1920x1080@119.99Hz", "1920x1080@60.00Hz", "1280x720@60.00Hz"]
    },
    {
        id: 1, name: "HDMI-A-1", model: "Dell", width: 2560, height: 1440, refreshRate: 144, scale: 1, x: 1920, y: 0,
        disabled: false, focused: false, mirrorOf: "none",
        availableModes: ["2560x1440@144.00Hz", "1920x1080@60.00Hz"]
    }
]))
ok("parseMonitors dedupes similar refresh modes & identifies internal panel",
    mons.length === 2 && mons[0].isInternal && mons[0].modes.length === 3 && !mons[1].isInternal, mons[0])
ok("snapshotSpecs builds exact restore strings",
    DP.snapshotSpecs(mons)[0] === "eDP-1,1920x1080@120.00,0x0,1", DP.snapshotSpecs(mons))
ok("presetSpecs extend/mirror/internal/external produce valid specs",
    DP.presetSpecs(mons, "extend").length === 2
    && DP.presetSpecs(mons, "mirror")[1].indexOf("mirror,eDP-1") > 0
    && DP.presetSpecs(mons, "internal")[1] === "HDMI-A-1,disable"
    && DP.presetSpecs(mons, "external")[0] === "eDP-1,disable")
ok("presetSpecs rejects mirror/external cleanly when single internal display",
    DP.presetSpecs([mons[0]], "mirror").length === 0 && DP.presetSpecs([mons[0]], "external").length === 0)
{   // hl.monitor() keeps an output's earlier fields, so leaving a mirror has to say mirror = ""
    const bin = mkdtempSync(join(tmpdir(), "display-ctl-"))
    try {
        writeFileSync(join(bin, "hyprctl"), "#!/bin/sh\nprintf %s \"$2\" > \"$OUT\"\n", { mode: 0o755 })
        const apply = specs => {
            const r = spawnSync("bash", [join(root, "tools/display-ctl.sh"), "apply", ...specs], { env: { ...process.env, PATH: bin + ":" + process.env.PATH, OUT: join(bin, "lua") } })
            return r.status === 0 ? readFileSync(join(bin, "lua"), "utf8") : r.status
        }
        ok("display-ctl names the mirror on every output, also to end one",
            /"HDMI-A-1".*mirror = "eDP-1"/.test(apply(DP.presetSpecs(mons, "mirror"))) && apply(DP.presetSpecs(mons, "extend")).split('mirror = ""').length === 3)
        ok("display-ctl refuses a spec it does not know", apply(['DP-1") os.exit() --,preferred,auto,1']) === 2)
    } finally { rmSync(bin, { recursive: true, force: true }) }
}

// ── 4. Offscreen QML compile & instantiation smoke ──────────────────────────────────────────────────
const dir = mkdtempSync(join(tmpdir(), "essentials-w2-"))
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

    TasksModule { id: tasksMod }
    DisplayModule { id: dispMod }
    EssentialsHost { id: host }

    Timer {
        interval: 250; running: true
        onTriggered: {
            if (tasksMod.Accessible.role !== Accessible.Button) return root.fail("tasksMod accessible missing")
            if (dispMod.Accessible.role !== Accessible.Button) return root.fail("dispMod accessible missing")
            if (typeof ProcessService.wanted !== "boolean") return root.fail("ProcessService wanted missing")
            if (typeof DisplayService.revertActive !== "boolean") return root.fail("DisplayService revertActive missing")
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
    ok("offscreen QML smoke loads TasksModule, DisplayModule, ProcessService, DisplayService & EssentialsHost",
        res.status === 0 && (res.stdout || "").includes("CHECK_OK"),
        { status: res.status, stdout: res.stdout, stderr: res.stderr })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log("essentials-wave2-check: " + pass + "/" + pass + " checks passed")
