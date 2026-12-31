#!/usr/bin/env node
// settings-looks-check — offscreen: HOME › Looks knows which look is on and how much changed since (PresetLoader.changes),
// for every preset; "N CHANGED" leaves out the games button the shell placed; ready widget layouts start the countdown and
// the widget style rows wait for a widget; a module option found by search opens its module.
import { mkdtempSync, mkdirSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const looks = readdirSync(join(root, "presets")).filter(f => f.endsWith(".json")).map(f => f.slice(0, -5))
const dir = mkdtempSync(join(tmpdir(), "settings-looks-"))
let failed = 0
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "presets", "tools", "integrations"]) symlinkSync(join(root, sub), join(shellDir, sub))
    // the real host, without its two layer-shell windows: there is no compositor here
    mkdirSync(join(shellDir, "modules"))
    for (const f of readdirSync(join(root, "modules"))) if (f !== "RuntimeCustomizer.qml") symlinkSync(join(root, "modules", f), join(shellDir, "modules", f))
    const host = readFileSync(join(root, "modules/RuntimeCustomizer.qml"), "utf8")
    const cut = host.replace("SettingsPanel { host: root }", "Item { }").replace(/\n    AutoRevertToast \{[\s\S]*?\n    \}\n/, "\n")
    if (cut.includes("AutoRevertToast {") || cut.includes("SettingsPanel {")) throw new Error("RuntimeCustomizer changed shape: update this check")
    writeFileSync(join(shellDir, "modules/RuntimeCustomizer.qml"), cut)
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules
import qs.modules.customizer
import "services/state"
import "services/state/StateHelpers.js" as SH
import "modules/customizer/SettingsIndex.js" as SettingsIndex

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m) }
    RuntimeCustomizer { id: rc }
    PresetLoader { id: presets }
    FloatingWindow {
        implicitWidth: 700; implicitHeight: 800; visible: true
        Column { width: 660; DesktopTab { id: desk; width: 660; ctx: rc } BarDecalsTab { id: bar; width: 660; ctx: rc } }
    }
    // a page builds the section that is open and no other, until the search asks for all of them
    Timer {
        interval: 500; running: true
        onTriggered: {
            const built = [], left = []
            for (const tab of [desk, bar]) for (const s of tab.children) if (s.settingsSection !== undefined) (s.page ? built : left).push(s.settingsSection)
            if (built.join() !== "wallpaper,layout" || left.length !== 6) fail("sections built too early or missing: " + built + " / " + left)
            rc.leanSections = false
        }
    }
    Timer {
        interval: 2500; running: true
        onTriggered: {
            if (rc.changedCount !== 0) fail("a new install already counts " + rc.changedCount + " changes")
            ShellState.set("layout", "games.placed", true)
            ShellState.editLayout(L => SH.putGamesOnBar(L))
            if (rc.changedCount !== 0) fail("the games button the shell placed counts as " + rc.changedCount + " changes")
            for (const look of ${JSON.stringify(looks)}) {
                const r = ShellState.applyPreset(look)
                if (r !== "OK") { fail(look + ": " + r); continue }
                if (ShellState.layout.look !== look) fail(look + " is not remembered")
                const n = presets.changes(look, ShellState)
                if (n !== 0) fail(look + " just applied, yet " + n + " changes")
                const w = ShellState.geometry.global.cornerRadius
                ShellState.set("geometry", "global.cornerRadius", w === 7 ? 9 : 7)
                if (presets.changes(look, ShellState) !== 1) fail(look + ": one change counts as " + presets.changes(look, ShellState))
            }
            if (presets.changes("", ShellState) !== -1 || presets.changes("nothing-like-it", ShellState) !== -1) fail("an unknown look has no count")
            const find = (item, pred) => { for (const c of item.children) { if (pred(c)) return c; const d = find(c, pred); if (d) return d } return null }
            const rows = ["Widget drawing style", "Widget surface", "Widget colours"].map(l => find(desk, c => c.label === l && c.options !== undefined))
            if (rows.some(r => !r)) return done("a widget style row is missing")
            rc.showSection("desktop", "widgets")
            if (WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length === 0 && rows.some(r => r.visible)) fail("widget style rows show on an empty desktop")
            const ready = find(desk, c => String(c.label || "").indexOf("Ready layouts") === 0)
            ready.chose("minimal")
            if (rc.countdown !== 10) fail("a ready widget layout does not start the countdown")
            // the offscreen display has no name to save widgets under; with one, they must be there now
            if (WidgetLayoutService.focusedOutput && !WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length) fail("the ready layout was not applied")
            rc.revert()
            if (WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length) fail("the ready layout was not taken back")
            // the look applied last may have its own weather; only the one placed here may be found
            for (const z of ["left", "center"]) ShellState.set("layout", "bars.top." + z, [])
            ShellState.set("layout", "bars.top.right", ["weather", "battery"])
            const e = SettingsIndex.search("weather units")[0]
            if (!e || e.kind !== "module") return done("weather units is not found")
            Ui.settingsTab = "bar"; rc.showSection("bar", "modules")
            if (!e.item.openModule() || bar.expandedModKey !== "top.right.weather") fail("weather did not open: " + bar.expandedModKey)
            row.running = true
        }
    }
    Timer { id: row; interval: 1200; onTriggered: root.done(SettingsIndex.rowOf("Weather units") ? "" : "the opened module has no Weather units row") }
    function done(m) { if (m) fail(m); console.log("CHECK_DONE"); Qt.quit() }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    for (const k of ["WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "HYPRLAND_INSTANCE_SIGNATURE"]) delete env[k]
    const res = spawnSync(process.env.QUICKSHELL || "quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 60000 })
    const lines = ((res.stdout || "") + "\n" + (res.stderr || "")).split("\n")
    const bad = lines.filter(l => l.includes("CHECK_FAIL") || (/WARN.*(TypeError|ReferenceError|Cannot assign|is not a type)|ERROR/.test(l) && !isNoDesktopWarning(l)))
    if (!lines.some(l => l.includes("CHECK_DONE"))) bad.push("the harness did not finish", ...lines.slice(-15))
    failed = bad.length
    for (const l of bad) console.log("FAIL " + l)
    if (!failed) console.log("PASS settings-looks: " + looks.length + " looks, the change count, widgets and module options")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
