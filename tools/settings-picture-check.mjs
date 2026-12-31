#!/usr/bin/env node
// settings-picture-check — what you change in Settings shows in the picture beside it (modules/apart/sheets). Offscreen: each
// setting below is changed on its own, its layer is drawn again, and the picture must differ from the one before.
// A new setting that changes how something looks belongs in CASES. SHOTS=<folder> keeps the pictures.
import { createHash } from "node:crypto"
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawn } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, isNoDesktopWarning, skip } from "./check-env.mjs"

if (!hasProgram("quickshell")) skip("quickshell is not installed")
const root = fileURLToPath(new URL("..", import.meta.url))
// the network module looks for its network while the check runs, so the bar goes without it
const BAR = [["layout", "bars.top.right", ["volume"]]]
const FRAME = [...BAR, ["geometry", "bezel.enabled", true], ["geometry", "bezel.mode", "solid"], ["geometry", "bezel.width", 14], ["geometry", "bezel.borderColorMode", "theme"], ["layout", "shadows.edges.frame", true]]
const LINES = [...BAR, ["layout", "shadows.lines", true], ["layout", "shadows.edges", {}]]
const NOFRAME = [...LINES, ["geometry", "frame.activeFrameMode", "none"], ["geometry", "windowFocus.mode", "none"]]
// sheet, what is set before, then [name, file, path, value] each on its own
const CASES = [
    ["BarSheet", BAR, [
        ["Screen frame", "geometry", "bezel", { enabled: true, mode: "solid", width: 14 }], ["Bar height", "layout", "bars.top.height", 42], ["Bar shape", "layout", "bars.top.shape", "full"],
        ["Gap around the bar", "layout", "bars.top.gapsOut", 20], ["Auto-hide", "layout", "bars.top.reveal.mode", "center"], ["Clock format", "layout", "clockFormat", "HH:mm:ss"],
        ["Module text", "geometry", "global.density", "icon"], ["Module text", "geometry", "global.density", "full"], ["Workspace style", "layout", "moduleOverrides", { "top.left.workspaces": { workspaceStyle: "pills" } }],
        ["Shell glass opacity", "geometry", "global.opacity", 0.3], ["Button style", "geometry", "global.buttonStyle", "disc"], ["Bar corners", "geometry", "global.cornerRadius", 20], ["Left bar", "layout", "bars.left", { enabled: true, top: ["clock"], center: [], bottom: ["volume"], width: 44 }]]],
    ["BarSheet", LINES, [["Bar border", "geometry", "global.border", "accent"], ["Border thickness", "geometry", "global.borderSize", 3], ["Border colour", "geometry", "global.borderColor", "signal"]]],
    ["BarSheet", FRAME, [
        ["Screen frame border off", "layout", "shadows.edges.frame", false], ["Frame border style", "geometry", "bezel.border", "accent"], ["Frame border width", "geometry", "bezel.borderWidth", 4],
        ["Frame border colour", "geometry", "bezel.borderColor", "nominal"], ["Frame thickness", "geometry", "bezel.width", 30], ["Frame fill", "geometry", "bezel.fill", "tinted"], ["Frame fill", "geometry", "bezel.fill", "gradient"],
        ["Frame opacity", "geometry", "bezel.opacity", 0.4], ["Frame rounding", "geometry", "bezel.innerRadius", 40], ["Bar in the frame", "geometry", "bezel.frameModes", { top: "floating" }]]],
    ["WindowsSheet", LINES, [
        ["Gaps between windows", "hypr", "decoration.gaps_in", 20], ["Window rounding", "hypr", "decoration.rounding", 20], ["Focused window opacity", "hypr", "decoration.active_opacity", 0.5],
        ["Other windows opacity", "hypr", "decoration.inactive_opacity", 0.5], ["Dim other windows", "hypr", "decoration.dim_inactive", true], ["Window layout", "hypr", "layout", "master"],
        ["Window frame", "geometry", "frame.activeFrameMode", "double-bevel"], ["Other windows' frame", "geometry", "frame.unfocusedFrameMode", "hairline"], ["Frame thickness", "geometry", "windowFocus.thickness", 4],
        ["Window frame colour", "geometry", "windowFocus.color", "nominal"], ["Borders off", "layout", "shadows.lines", false]]],
    ["WindowsSheet", NOFRAME, [["Window border thickness", "hypr", "decoration.border_size", 6], ["Focused border colour", "geometry", "hyprBorder", { active: "nominal" }], ["Other borders' colour", "geometry", "hyprBorder", { inactive: "signal" }]]],
    ["WidgetsSheet", [], [["App dock", "layout", "appDock.enabled", true], ["Desk pet", "hud", "pet.enabled", true]]],
    ["PanelsSheet", LINES, [
        ["Launcher style", "layout", "launcherStyle", "classic"], ["Panel transparency", "geometry", "global.opacity", 0.3], ["Panel corners", "geometry", "global.cornerRadius", 14], ["Cut corners", "geometry", "global.chamferSize", 14],
        ["Panel border", "geometry", "global.border", "accent"], ["Panel border colour", "geometry", "global.borderColor", "signal"], ["Music player", "layout", "player.look", "glass"], ["Text size", "layout", "textSize", "larger"]]],
    ["StartSheet", [], [["Pointer size", "layout", "pointer.size", 64], ["Hot corner", "layout", "hotCorners.tl", "lock"], ["Apps that start", "layout", "startApps", ["some.app"]]]],
    ["LightSheet", LINES, [
        ["Text size", "layout", "textSize", "larger"], ["Corners", "geometry", "global.cornerRadius", 14], ["Glass", "geometry", "global.opacity", 0.3], ["Border colour", "geometry", "global.borderColor", "signal"],
        ["Borders off", "layout", "shadows.lines", false], ["Font", "theme", "fonts", { ui: "DejaVu Serif" }]]]
]
const PARTS = 3                                                             // shells side by side
const dir = mkdtempSync(join(tmpdir(), "settings-picture-"))
const jobs = Array.from({ length: PARTS }, () => [])
CASES.forEach((c, i) => jobs[i % PARTS].push([i, ...c]))
const shell = (list, shots) => `import QtQuick
import Quickshell
import qs.services
import qs.modules.apart.sheets

ShellRoot {
    id: root
    readonly property var groups: (${JSON.stringify(list)})
    readonly property string shots: ${JSON.stringify(shots)}
    property int g: 0
    property int c: -4                      // below -2: it settles; -2: the picture before, -1: once more, unchanged
    property var kept
    property bool warm: false               // the first thing mounted in a new window is not always drawn: it is mounted twice
    function at(o, p) { return p.split(".").reduce((x, k) => x === undefined || x === null ? undefined : x[k], o) }
    function put(e) { ShellState.set(e[e.length - 3], e[e.length - 2], e[e.length - 1]) }
    function begin() {
        if (g >= groups.length) { console.log("CHECK_OK"); Qt.quit(); return }
        for (const e of groups[g][2]) put(e)
        c = -4; stand.active = false; stand.sourceComponent = kinds[groups[g][1]]; stand.active = true
        wait.interval = 1000; wait.restart()
    }
    readonly property var kinds: ({ BarSheet: a, WindowsSheet: b, WidgetsSheet: w, PanelsSheet: p, LightSheet: l, StartSheet: s })
    Component { id: a; BarSheet { sheet: fake } }
    Component { id: b; WindowsSheet { sheet: fake } }
    Component { id: w; WidgetsSheet { sheet: fake } }
    Component { id: p; PanelsSheet { sheet: fake } }
    Component { id: l; LightSheet { sheet: fake } }
    Component { id: s; StartSheet { sheet: fake } }
    QtObject {
        id: fake
        readonly property bool mine: true
        readonly property real px: 1.6
        readonly property real under: 0
        readonly property QtObject stage: QtObject { readonly property var panel: ({ outputName: "" }); readonly property Item shelfRoom: shelf }
    }
    FloatingWindow {
        implicitWidth: 1280; implicitHeight: 720; visible: true
        Rectangle { id: table; anchors.fill: parent; color: "gray"; Loader { id: stand; anchors.fill: parent } }
        Item { id: shelf; visible: false }
    }
    Timer {
        id: wait
        interval: 1200; running: true
        onTriggered: {
            if (root.c === -4 && !root.warm) { root.warm = stand.active; root.begin(); return }
            const grp = root.groups[root.g]
            table.grabToImage(r => {
                r.saveToFile(root.shots + "/" + grp[0] + "_" + (root.c < 0 ? ["settle", "settle", "before", "still"][root.c + 4] : root.c) + ".png")
                if (root.c >= 0) { const e = grp[3][root.c]; ShellState.set(e[1], e[2], root.kept) }
                root.c++
                if (root.c >= grp[3].length) { root.g++; if (root.g < root.groups.length) { stand.active = false } root.begin(); return }
                if (root.c >= 0) { const e = grp[3][root.c]; root.kept = root.at(ShellState[e[1]], e[2]); if (root.kept !== undefined) root.kept = JSON.parse(JSON.stringify(root.kept)); again.start() }      // clone-ok: a plain value of a test
                else wait.restart()
            })
        }
    }
    // the last change goes back first, then the next one is made
    Timer { id: again; interval: 60; onTriggered: { const e = root.groups[root.g][3][root.c]; ShellState.set(e[1], e[2], e[3]); wait.interval = 450; wait.restart() } }
}
`
let failed = 0
// tried twice: the clock on the bar can turn over between two pictures
const run = async (list, n) => { const first = await once(list, n, ""); const bad = first.length ? await once(list, n, "b") : []; for (const m of bad) { failed++; console.log(m) } }
const once = (list, n, go) => new Promise(done => {
    const said = [], base = join(dir, "p" + n + go), shots = process.env.SHOTS || join(dir, "shots")
    for (const d of ["shell", "runtime", "state"]) mkdirSync(join(base, d), { recursive: true })
    mkdirSync(shots, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(base, "shell", sub))
    writeFileSync(join(base, "shell", "shell.qml"), shell(list, shots))
    const env = { ...process.env, QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "software", XDG_RUNTIME_DIR: join(base, "runtime"), XDG_STATE_HOME: join(base, "state"), HOME: base }
    for (const k of ["WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "HYPRLAND_INSTANCE_SIGNATURE"]) delete env[k]
    const p = spawn("quickshell", ["-p", join(base, "shell")], { env })
    let out = ""
    p.stdout.on("data", d => out += d); p.stderr.on("data", d => out += d)
    const stop = setTimeout(() => p.kill("SIGKILL"), 90000)
    p.on("close", () => {
        clearTimeout(stop)
        const bad = out.split("\n").filter(l => /(WARN|ERROR)/.test(l) && /TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type|Required property|ERROR/.test(l) && !isNoDesktopWarning(l))
        if (!out.includes("CHECK_OK") || bad.length) { said.push("FAIL part " + n + " did not finish cleanly\n" + (bad.length ? bad.slice(0, 8) : out.split("\n").slice(-12)).join("\n")) }
        for (const [i, sheet, , cases] of list) {
            const sum = k => { const f = join(shots, i + "_" + k + ".png"); return existsSync(f) ? createHash("sha1").update(readFileSync(f)).digest("hex") : "" }
            const before = sum("before")
            if (!before || before !== sum("still")) { said.push(`FAIL ${sheet}: the picture is missing or moves by itself (group ${i})`) }
            cases.forEach((c, k) => { const s = sum(k); if (!s || s === before) { said.push(`FAIL ${sheet}: "${c[0]}" (${c[1]} ${c[2]} = ${JSON.stringify(c[3])}) does not show`) } })
        }
        done(said)
    })
})
try { await Promise.all(jobs.map(run)) } finally { rmSync(dir, { recursive: true, force: true }) }
if (failed) process.exit(1)
console.log("settings-picture-check: OK (" + CASES.reduce((n, c) => n + c[2].length, 0) + " settings show in their picture)")
