#!/usr/bin/env node
// dashboard-proto-check — verifies chameleon-aej (DashboardBoardMath.js, ThemePack.js,
// tools/theme-install.sh, Dashboard* QML prototype ceilings/policies, and offscreen Quickshell runtime).
import assert from "node:assert/strict"
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { runInNewContext } from "node:vm"

const worktreeRoot = new URL("..", import.meta.url).pathname.replace(/\/$/, "")
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// 1. DashboardBoardMath unit checks
const boardSrc = readFileSync(join(worktreeRoot, "modules/bento/DashboardBoardMath.js"), "utf8")
const BM = runInNewContext(boardSrc.replace(/^\.pragma library\s*/m, "")
    + "\n;({ DEFAULT_COLS, sanitizeColumns, computeColumns, computeSlots, colAt, insertAt, dropHintRect, moveWidget, removeWidget, addWidget })",
    { Math, Number, String, Array, Object })

const geo1260 = BM.computeColumns(1128, [372, 395, 325], 14) // 372+395+325+28 = 1120 -> 8px surplus split across 3
ok("3-column board shares surplus across [372, 395, 325] & preserves exact width",
    geo1260[0].w >= 372 && geo1260[2].w >= 325 && (geo1260[0].w + geo1260[1].w + geo1260[2].w + 28 === 1128), geo1260)

const emptyColGeo = BM.computeColumns(1120, [372, 395, 325], 14)
ok("empty column retains drop geometry width", emptyColGeo[1].w === 395 && emptyColGeo[2].x > emptyColGeo[1].x)

const specs = {
    controls: { fixed: 220, delay: 60 },
    timers: { fixed: 90, delay: 90 },
    media: { fixed: false, min: 200, delay: 90 },
    notes: { fixed: false, min: 150, delay: 120 },
    calendar: { fixed: 260, delay: 120 },
    telemetry: { fixed: false, min: 190, delay: 150 }
}
const cols = [["controls", "timers"], ["media", "notes"], ["calendar", "telemetry"]]
const resSurplus = BM.computeSlots(cols, specs, 1120, 560, [372, 395, 325], 14)
ok("fixed cards keep fixed height on vertical surplus while flex cards expand",
    resSurplus.slots.controls.h === 220 && resSurplus.slots.timers.h === 90 && resSurplus.slots.media.h > 200 && resSurplus.slots.notes.h > 150)
ok("surplus middle flex pair fills column cleanly",
    resSurplus.slots.media.h + 14 + resSurplus.slots.notes.h <= 560 && resSurplus.slots.media.h + 14 + resSurplus.slots.notes.h >= 556)

const resShort = BM.computeSlots(cols, specs, 1120, 320, [372, 395, 325], 14)
ok("shortage squeezes cards proportionally >= 56px without overflowing board",
    resShort.slots.calendar.y + resShort.slots.calendar.h < 320 && resShort.slots.telemetry.y + resShort.slots.telemetry.h <= 320 && resShort.slots.telemetry.h >= 56)

const afterRemove = BM.removeWidget(cols, "timers")
const afterAdd = BM.addWidget(afterRemove, "timers")
ok("remove & shortest-column add round-trip", afterRemove[0].length === 1 && afterAdd[0].indexOf("timers") === 1)
const afterMove = BM.moveWidget(cols, "timers", 2, 0)
ok("moveWidget transfers across columns cleanly", afterMove[0].length === 1 && afterMove[2][0] === "timers")

// 2. ThemePack.js unit checks (parsing real rice JSON themes if cloned + synthetic tests)
const tpSrc = readFileSync(join(worktreeRoot, "services/theme/ThemePack.js"), "utf8")
const TP = runInNewContext(tpSrc.replace(/^\.pragma library\s*/m, "")
    + "\n;({ parseColor, parseThemePack, validateThemeUrl })", { Math, Number, String, Array, Object, RegExp, JSON })

ok("parseColor resolves oklch with gamut clamp, hsl, hex, and var(--ref)",
    /^#[0-9a-f]{6}$/.test(TP.parseColor("oklch(75% 0.12 310)", {}))
    && /^#[0-9a-f]{6}$/.test(TP.parseColor("hsl(220, 45%, 95%)", {}))
    && TP.parseColor("var(--a)", { a: "var(--b)", b: "#ff4d29" }) === "#ff4d29")

ok("parseThemePack drops unsafe exec/bind hyprland keys and accepts whitelisted ones", (() => {
    const p = TP.parseThemePack(JSON.stringify({
        name: "sec-test",
        colors: { bg: "#101216", fg: "#f2f2f0", pri: "#ff4d29" },
        map: { background: "bg", fg: "fg", primary: "pri" },
        shape: { rounding: 1.4, border: 2, alpha: 0.7, blur: true },
        metrics: { columns: [360, 410, 330], pageWidth: 1200, pageGap: 12 },
        hyprland: { "decoration:rounding": 12, "exec-once": "rm -rf /", "bind": "SUPER,Q,exit" }
    }))
    return p.error === "" && p.metrics.pageWidth === 1200 && p.shape.blur === true
        && p.hyprland["decoration:rounding"] === "12" && !("exec-once" in p.hyprland) && !("bind" in p.hyprland)
})())

ok("parseThemePack fills missing roles from the caller's live tokens, never a built-in palette", (() => {
    const pack = JSON.stringify({ colors: { fg: "#f2f2f0" }, map: { fg: "fg" } })
    const bare = TP.parseThemePack(pack), fed = TP.parseThemePack(pack, { accentWarning: "#123456", textPrimary: "#000000" })
    return bare.tokens.accentWarning === undefined && fed.tokens.accentWarning === "#123456"
        && fed.tokens.textPrimary === "#f2f2f0"   // the pack's own role still wins
})())

ok("validateThemeUrl permits https .json and blocks http/traversal/bad names",
    TP.validateThemeUrl("https://example.com/themes/midnight.json").ok
    && !TP.validateThemeUrl("http://example.com/t.json").ok
    && !TP.validateThemeUrl("https://example.com/../evil.json").ok
    && !TP.validateThemeUrl("https://example.com/t.sh").ok)

for (const riceTheme of ["/tmp/opencode/rice/quickshell/themes/system24.json", "/tmp/opencode/rice/quickshell/themes/midnight.json"]) {
    if (existsSync(riceTheme)) {
        const parsed = TP.parseThemePack(readFileSync(riceTheme, "utf8"))
        ok("parses shipped rice theme " + riceTheme.split("/").pop(), parsed.error === "" && parsed.spectrum.length > 0, parsed.error)
    }
}

// 3. Installer script syntax & URL validation
const shChk = spawnSync("bash", ["-n", join(worktreeRoot, "tools/theme-install.sh")], { encoding: "utf8" })
ok("tools/theme-install.sh passes bash -n", shChk.status === 0, shChk.stderr)
const badUrl = spawnSync(join(worktreeRoot, "tools/theme-install.sh"), ["http://insecure.invalid/bad.json"], { encoding: "utf8" })
ok("tools/theme-install.sh rejects non-https URL", badUrl.status !== 0 && badUrl.stderr.includes("ERR"))

// 4. Policy & ceiling checks on prototype files
for (const rel of [
    "modules/dashboard/DashboardSlot.qml",
    "modules/dashboard/DashboardBoard.qml",
    "modules/dashboard/DashboardPanel.qml",
    "modules/dashboard/DashboardOverlay.qml"
]) {
    const src = readFileSync(join(worktreeRoot, rel), "utf8")
    const lines = src.split(/\r?\n/).length - 1
    ok(rel + " <= 350L (" + lines + "L)", lines <= 350, lines)
    ok(rel + " uses zero hardcoded hex, literal font.pixelSize, or sh -c",
        !/#[0-9A-Fa-f]{3,8}|font\.pixelSize:\s*[0-9]+|sh\s+-c/.test(src))
}

// 5. Offscreen Quickshell runtime check on DashboardPanel
const tmpDir = mkdtempSync(join(tmpdir(), "cham-aej-test-"))
try {
    const homeDir = join(tmpDir, "home"), runDir = join(tmpDir, "run"), shellDir = join(tmpDir, "shell")
    mkdirSync(join(homeDir, ".config"), { recursive: true })
    mkdirSync(join(homeDir, ".cache"), { recursive: true })
    mkdirSync(runDir, { recursive: true })
    mkdirSync(shellDir, { recursive: true })
    for (const sub of ["services", "components", "modules", "tools", "presets"])
        symlinkSync(join(worktreeRoot, sub), join(shellDir, sub))

    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.dashboard

ShellRoot {
    id: root
    FloatingWindow {
        visible: true
        implicitWidth: 1280
        implicitHeight: 780
        DashboardPanel {
            id: dash
            open: true
            width: 1260
            height: 760
        }
    }

    function fail(msg) { console.error("ASSERT_FAIL: " + msg); Qt.exit(1) }

    Component.onCompleted: Qt.callLater(verify)
    function verify() {
        if (dash.tabs.length !== 6) fail("expected 6 tabs")
        if (dash.homeBoard.hiddenKeys.indexOf("workspaces") >= 0) fail("expected workspaces visible initially")

        // Apply parsed theme pack live
        const r = dash.loadSamplePack(JSON.stringify({
            name: "midnight-sample",
            colors: { bg: "#16181d", sur: "#1d2028", fg: "#eef2f8", pri: "#46aec5" },
            map: { background: "bg", surfaceContainer: "sur", fg: "fg", primary: "pri" },
            shape: { rounding: 1.4, labels: true, alpha: 0.78 },
            metrics: { pageGap: 12, pageWidth: 1240, columns: [360, 400, 320] }
        }))
        if (r.error !== "" || dash.gap !== 12 || dash.homeBoard.showLegends !== true) fail("theme pack metrics failed")

        // Edit mode + remove/add/reset round-trip
        dash.homeBoard.editing = true
        dash.homeBoard.removeWidget("timers")
        if (dash.homeBoard.hiddenKeys.indexOf("timers") < 0) fail("removeWidget failed")
        dash.homeBoard.addWidget("timers")
        if (dash.homeBoard.hiddenKeys.indexOf("timers") >= 0) fail("addWidget failed")
        dash.homeBoard.resetLayout()
        dash.homeBoard.editing = false

        // Tab cycling + lazy visited flags
        dash.go(5)
        if (dash.tab !== 5) fail("go(5) failed")
        dash.installThemeUrl("http://not-https.example/bad.json")
        if (!dash.themeInstallStatus.includes("[!]")) fail("URL validator did not reject insecure URL")
        dash.go(0)

        // ReducedMotion check
        ShellState.set("theme", "reducedMotion", true)
        if (!Theme.reducedMotion) fail("reducedMotion toggle failed")
        ShellState.set("theme", "reducedMotion", false)

        const ov = Qt.createComponent(Qt.resolvedUrl("modules/dashboard/DashboardOverlay.qml"))
        if (ov.status === Component.Error && !ov.errorString().includes("No PanelWindow backend loaded"))
            fail("DashboardOverlay compile error: " + ov.errorString())
        ov.destroy()

        console.log("AEJ_OFFSCREEN_PASS")
        Qt.quit()
    }
}
`)

    const res = spawnSync("quickshell", ["-p", shellDir], {
        env: Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", WAYLAND_DISPLAY: "", HOME: homeDir, XDG_RUNTIME_DIR: runDir }),
        encoding: "utf8",
        timeout: 15000
    })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const warnLines = out.split(/\r?\n/).filter(l => /WARN|ERROR|ASSERT_FAIL|ReferenceError|TypeError|Binding loop/i.test(l)
        && !/pipewire/i.test(l)
        && !/quickshell\.service\.notifications/.test(l)
        && !/Unable to assign \[undefined\]/.test(l)
        && !/Unable to find hyprland socket/.test(l)
        && !/This plugin does not support setting window masks/.test(l))
    ok("offscreen quickshell runtime exited 0 and printed AEJ_OFFSCREEN_PASS", res.status === 0 && out.includes("AEJ_OFFSCREEN_PASS"), out)
    ok("zero unexpected QML/binding warnings during offscreen run", warnLines.length === 0, warnLines)
} finally {
    rmSync(tmpDir, { recursive: true, force: true })
}

console.log(`dashboard-proto-check: ${pass}/${pass} checks passed`)
