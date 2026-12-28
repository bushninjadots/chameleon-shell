#!/usr/bin/env node
// workspace-layout-check — every route to a window layout takes the same names: the main layout, one workspace's own layout,
// settings written over IPC and settings files. Runs the real Hypr service offscreen with a stand-in hyprctl.
//   node tools/workspace-layout-check.mjs
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { runInNewContext } from "node:vm"
import { hasProgram, skip } from "./check-env.mjs"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "ws-layout-"))
let fails = 0
const ok = (name, good, got = "") => { console.log((good ? "ok   " : "FAIL ") + name + (good ? "" : "  got: " + JSON.stringify(got))); if (!good) fails++ }
const good = ["scrolling", "dwindle", "master"], bad = ["", "default", "Master", "monocle", "master, monitor:DP-1", "x\")) os.exit()", null, 3, {}, ["master"]]
try {
    const V = {}; runInNewContext(validatorSource() + "\n;Object.assign(V, { checkValue, checkDocument })", { V, JSON, Math, Number, Object, Array, String })
    ok("saved settings take the three layouts", good.every(l => V.checkValue("hypr", "workspaceLayouts.3", l) === "" && V.checkDocument("hypr", { workspaceLayouts: { 12: l } }, {}) === ""))
    const through = bad.filter(l => l !== null && V.checkValue("hypr", "workspaceLayouts", { 3: l }) === "")
    ok("and nothing else", through.length === 0, through)
    const ids = ["0", "-1", "1.5", "name:web", "1, layout:master", "01", ""].filter(w => V.checkValue("hypr", "workspaceLayouts", { [w]: "master" }) === "")
    ok("for numbered workspaces only", ids.length === 0, ids)
    ok("no layouts at all is fine", V.checkValue("hypr", "workspaceLayouts", {}) === "" && V.checkValue("hypr", "workspaceLayouts.3", undefined) === "")
    ok("the main layout keeps whatever Hyprland reports", V.checkValue("hypr", "layout", "monocle") === "")

    if (!hasProgram("quickshell")) { if (!fails) skip("quickshell is not installed (the validator cases passed)"); process.exit(1) }
    const app = join(dir, "app"), bin = join(dir, "bin"), log = join(dir, "hyprctl.log")
    for (const d of [app, bin, join(dir, "run"), join(dir, ".config/hypr")]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const s of ["services", "components", "modules", "tools", "presets"]) symlinkSync(join(root, s), join(app, s))
    mkdirSync(join(app, "state"))
    writeFileSync(join(bin, "hyprctl"), `#!/bin/bash\nprintf '%s\\n' "$*" >> "${log}"\n`, { mode: 0o755 })
    writeFileSync(join(bin, "notify-send"), "#!/bin/bash\n", { mode: 0o755 })
    writeFileSync(join(app, "shell.qml"), `import QtQuick
import Quickshell
import "services"
ShellRoot {
    readonly property var bad: ${JSON.stringify(bad.filter(b => b !== "" && b !== "default" && b !== null))}
    readonly property bool early: ShellState.loaded && Hypr.lua      // both services start now, not at the first call
    Timer { interval: 700; running: true; onTriggered: {
        console.log("LOADED " + JSON.stringify(ShellState.hypr.workspaceLayouts))
        const refused = bad.filter(b => String(Hypr.setWorkspaceLayout(4, b)).startsWith("ERR"))
        const ids = ["x", 0, -99, "1, layout:master"].filter(w => String(Hypr.setWorkspaceLayout(w, "master")).startsWith("ERR"))
        console.log("REFUSED " + refused.length + " " + ids.length + " " + JSON.stringify(ShellState.hypr.workspaceLayouts))
        console.log("IPC " + ShellState.setFromIpc("hypr", "workspaceLayouts.5", "spiral"))
        for (const [w, l] of [[1, "scrolling"], [2, "dwindle"], [3, "master"]]) if (Hypr.setWorkspaceLayout(w, l)) console.log("GOOD REFUSED")
        Hypr.setWorkspaceLayout(9, "default")
        console.log("SET " + JSON.stringify(ShellState.hypr.workspaceLayouts))
        done.start()
    } }
    Timer { id: done; interval: 900; onTriggered: Qt.quit() }
}
`)
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, HOME: dir, XDG_CONFIG_HOME: join(dir, ".config"), XDG_CACHE_HOME: join(dir, ".cache"), XDG_RUNTIME_DIR: join(dir, "run"), QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "software" }
    delete env.WAYLAND_DISPLAY; delete env.DBUS_SESSION_BUS_ADDRESS; delete env.HYPRLAND_INSTANCE_SIGNATURE
    for (const lua of [false, true]) {
        const kind = lua ? "Lua config: " : "classic config: "
        rmSync(log, { force: true })
        writeFileSync(join(app, "state/hypr.json"), JSON.stringify({ version: 1, workspaceLayouts: { 7: "spiral", 8: "scrolling", 9: "master" } }))
        if (lua) writeFileSync(join(dir, ".config/hypr/hyprland.lua"), "")
        const run = spawnSync("timeout", ["30", "quickshell", "--no-color", "-n", "-p", app], { env, encoding: "utf8" })
        const out = (run.stdout || "") + (run.stderr || ""), said = k => out.match(new RegExp(k + " (.*)"))?.[1]
        const calls = existsSync(log) ? readFileSync(log, "utf8") : ""
        ok(kind + "a bad saved layout is dropped alone", said("LOADED") === '{"8":"scrolling","9":"master"}', said("LOADED") ?? out.slice(-1500))
        ok(kind + "a bad layout or workspace is refused and not kept", said("REFUSED") === (bad.length - 3) + ' 4 {"8":"scrolling","9":"master"}', said("REFUSED"))
        ok(kind + "the same over IPC", String(said("IPC")).startsWith("ERR: hypr.workspaceLayouts.5 must be one of"), said("IPC"))
        ok(kind + "the three layouts are set and default clears", said("SET") === '{"1":"scrolling","2":"dwindle","3":"master","8":"scrolling"}' && !out.includes("GOOD REFUSED"), said("SET"))
        // three programs started side by side write this log in any order, and the order between workspaces means nothing
        const rules = calls.split("\n").filter(l => /workspace_rule|^keyword workspace/.test(l)).sort()
        ok(kind + "Hyprland hears those three and nothing else", rules.length === 3 && good.every((l, i) => rules[i].includes(l) && rules[i].includes(lua ? `"${i + 1}"` : ` ${i + 1}, layout:`)), rules)
        const saved = JSON.parse(readFileSync(join(app, "state/hypr.json"), "utf8")).workspaceLayouts
        ok(kind + "that is what is saved", JSON.stringify(saved) === '{"1":"scrolling","2":"dwindle","3":"master","8":"scrolling"}', saved)
    }
} finally { rmSync(dir, { recursive: true, force: true }) }
process.exit(fails ? 1 : 0)
