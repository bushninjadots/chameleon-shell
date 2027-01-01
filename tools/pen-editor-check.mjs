#!/usr/bin/env node
// pen-editor-check — offscreen smoke test for the SYS.CFG port of the pen.dev sandbox inspector (modules/customizer/pen,
// mounted in STYLE): every card mounts clean, the spring graph plots, a look reads its palette, harmless layout keys write at once (no countdown),
// and the tokens JSON card rejects bad input and applies good input. Also runs TokensApply.plan in node via vm.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0

// ── TokensApply.plan in node (StateValidator injected as V) ──
{
    const ctx = {}
    vm.createContext(ctx)
    vm.runInContext(validatorSource().replace(/^\.pragma library.*$/m, ""), ctx)
    const V = {}
    for (const k of ["checkPath", "checkValue"]) V[k] = ctx[k]
    const ctx2 = { V }
    vm.createContext(ctx2)
    vm.runInContext(readFileSync(join(root, "modules/customizer/pen/TokensApply.js"), "utf8").replace(/^\.(pragma|import).*$/gm, ""), ctx2)
    const cases = [
        [ctx2.plan("{", "all").error, true, "bad json"],
        [ctx2.plan("[]", "all").error, true, "array"],
        [ctx2.plan('{"hud":{}}', "all").error, true, "unknown domain key"],
        [ctx2.plan('{"barStyle":"neon"}', "layout").error, true, "bad enum"],
        [ctx2.plan('{"layout":{"barStyle":"relay"},"theme":{"motion":"pop"}}', "all").writes?.length, 2, "two writes"],
        [ctx2.plan('{"version":1}', "layout").error, true, "nothing to apply"],
    ]
    for (const [got, want, name] of cases) {
        const ok = want === true ? typeof got === "string" && got.length > 0 : got === want
        if (!ok) { failed++; console.log("FAIL TokensApply " + name + ": " + JSON.stringify(got)) }
    }
    if (!failed) console.log("PASS TokensApply.plan")
}

const dir = mkdtempSync(join(tmpdir(), "pen-editor-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.customizer
import qs.modules.customizer.pen

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    QtObject {
        id: ctx
        property int countdown: 0
        property int risks: 0
        property string lastPreset: ""
        function risky(text, apply) { apply(); risks++; countdown = 10 }
        function previewPreset(name, label) { risky("Apply " + label, () => ShellState.applyPreset(name)); lastPreset = name }
    }
    FloatingWindow {
        implicitWidth: 420; implicitHeight: 900; visible: true
        Flickable {
            anchors.fill: parent; contentHeight: col.implicitHeight
            ColumnLayout {
                id: col
                width: 400
                PenShellCard { id: shellCard; ctx: ctx }
                InkwellCard { id: inkCard; ctx: ctx }
                PenWallCard { id: wallCard; ctx: ctx; open: true }
                PenMotionCard { id: motionCard; ctx: ctx }
                PenEventsCard { id: eventsCard; ctx: ctx; open: true }
                PenTokensCard { id: tokens; ctx: ctx }
                PenLookRow { id: neon; Layout.fillWidth: true; presetId: "neon-noir"; name: "Neon Noir"; desc: "x" }
                SpringGraph { id: graph; Layout.fillWidth: true }
            }
        }
        Timer {
            interval: 600; running: true
            onTriggered: {
                if (graph.openRun.pts.length !== graph.samples + 1) return root.fail("spring graph points " + graph.openRun.pts.length)
                if (!(graph.open90Ms > 0 && graph.close90Ms > 0)) return root.fail("spring 90% times " + graph.open90Ms + "/" + graph.close90Ms)
                if (!neon.tokens || !neon.tokens.accentSignal) return root.fail("neon-noir palette not read")
                ShellState.set("layout", "barStyle", "relay")
                if (ShellState.layout.barStyle !== "relay") return root.fail("barStyle not written")
                inkCard.put("place", "top-right")
                if (ShellState.layout.inkwell.place !== "top-right") return root.fail("inkwell place not written")
                wallCard.put("wallProceduralParams.seed", 42)
                if (ctx.risks !== 0) return root.fail("a harmless choice started the 10 s countdown")
                if (wallCard.param("seed") !== 42 || wallCard.param("saturation") !== 0.86) return root.fail("wall params " + JSON.stringify(wallCard.params))
                tokens.open = true
                if (tokens.status !== "" || tokens.snapshot().layout === undefined) return root.fail("tokens refresh")
                tokens.domain = "layout"
                tokens.apply()
                if (tokens.statusError) return root.fail("unchanged layout JSON rejected: " + tokens.status)
                tokens.domain = "theme"
                tokens.refresh()
                tokens.apply()
                if (tokens.statusError) return root.fail("theme JSON rejected: " + tokens.status)
                ctx.previewPreset("neon-noir", "NEON NOIR")
                if (ShellState.layout.barStyle !== "classic" || ShellState.layout.moduleOverrides["bottom.notch0.clock"].clockStyle !== "glitch") return root.fail("neon-noir preview")
                console.log("CHECK_OK pen-editor risks=" + ctx.risks)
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
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|qml)|ERROR|WARN scene:/i.test(l))
    const pass = out.includes("CHECK_OK pen-editor") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL pen-editor smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS pen-editor smoke")
    if (process.env.PEN_EDITOR_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
