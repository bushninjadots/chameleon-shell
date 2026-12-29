#!/usr/bin/env node
// command-palette-check — tests CommandPalette.js and Launcher / LauncherProviders ceilings & hygiene.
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
function ok(name, cond, detail) { assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : "")); pass++ }

const CP = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/launcher/CommandPalette.js"), "utf8"))
    + "\n;Object.assign(CP, { fuzzyScore, parsePrefix, parseTimerAction, shellActions, rankActions, rankSettings, rankNotes, rankWindows, rankAgents })",
    { CP, Math, String, Number, Array, Object, Boolean, RegExp }
)

ok("parsePrefix > and cmd: -> actions", CP.parsePrefix("> dnd").mode === "actions" && CP.parsePrefix("cmd: gaming").term === "gaming")
ok("parsePrefix n+ -> noteAdd", CP.parsePrefix("n+ buy milk").mode === "noteAdd" && CP.parsePrefix("n+ buy milk").term === "buy milk")
ok("parsePrefix n/w/a/t", CP.parsePrefix("n todo").mode === "notes" && CP.parsePrefix("w zen").mode === "windows" && CP.parsePrefix("a claude").mode === "agents" && CP.parsePrefix("t shot").mode === "timeline")
ok("a bare letter still searches apps", ["n", "w", "a", "t", "W"].every(c => CP.parsePrefix(c) === null) && CP.parsePrefix("a ").mode === "agents")
ok("parsePrefix null on normal query", CP.parsePrefix("firefox") === null)
ok("parsePrefix = -> calc", CP.parsePrefix("= 2+2").mode === "calc" && CP.parsePrefix("= 2+2").term === "2+2" && CP.parsePrefix("  =").term === "")
ok("parsePrefix : -> emoji", CP.parsePrefix(": rocket").mode === "emoji" && CP.parsePrefix(": rocket").term === "rocket")
ok("cmd: still actions, not emoji", CP.parsePrefix("cmd: gaming").mode === "actions")

ok("fuzzyScore exact > prefix > substring > subseq",
    CP.fuzzyScore("zen", "zen") > CP.fuzzyScore("zen", "zen-browser")
    && CP.fuzzyScore("zen", "zen-browser") > CP.fuzzyScore("zen", "rozen")
    && CP.fuzzyScore("zb", "zen-browser") > 0)

ok("rankActions finds context gaming", CP.rankActions("gaming")[0].arg === "gaming")
const actions = CP.shellActions()
ok("all 111 actions have unique IDs", actions.length === 111 && new Set(actions.map(a => a.id)).size === actions.length)
for (const [query, action, arg, kind = "CMD"] of [
    ["flow aurora", "backdrop", "aurora"],
    ["flow currents", "backdrop", "vortex"],
    ["wake lively", "pointerInk", "lively"],
    ["ink light", "inkLevel", "light"],
    ["ink off", "inkLevel", "off"],
    ...["crescent", "halo", "eclipse", "trilobe", "spiral", "fracture", "bloom", "vortex", "binary", "logogram", "nebula"].map(name => ["glyph " + name, "inkGlyph", name]),
    ["glyph morph", "inkGlyph", "morph"],
    ["focus 12m tea", "timer", "12:tea", "TIMER"],
    ["timer 5", "timer", "5", "TIMER"],
    ["widget github", "widgetAdd", "github"],
    ["widget activity", "widgetAdd", "sysactivity"],
    ["widget git", "widgetAdd", "gitinfo"],
    ["widgets coding", "widgetPreset", "coding"],
    ["git refresh", "gitRefresh", ""],
    ["widget clock", "widgetAdd", "clock"],
    ["widget lyrics", "widgetAdd", "lyrics"],
    ["widget continue playing", "widgetAdd", "games"],
    ["widget your week", "widgetAdd", "week"],
    ["widget your songs", "widgetAdd", "songs"],
    ["widget artist wiki", "widgetAdd", "wiki"],
    ["widget front page", "widgetAdd", "paper"],
    ["widget herdr", "widgetAdd", "herdr"],
    ["widget visualizer", "widgetAdd", "visualizer"],
    ["visualiser horizon", "visStyle", "horizon"],
    ["widgets creator", "widgetPreset", "creator"],
    ["bento monolith", "bentoStyle", "monolith"],
    ["lock screen", "lock", ""],
    ["keybinds", "keybinds", ""],
    ["safe mode", "safeReset", ""],
    ["widget weather", "widgetAdd", "weather"]
]) {
    const top = CP.rankActions(query)[0]
    ok("top action for " + query, top?.action === action && top.arg === arg && top.kind === kind, top)
}
ok("reject out-of-range durations", CP.parseTimerAction("timer 0") === null && CP.parseTimerAction("timer 999") === null
    && CP.parseTimerAction("focus 241m") === null)
ok("duration limits and original label", CP.parseTimerAction("timer 1 min").arg === "1"
    && CP.rankActions("FOCUS 240 minutes Tea: Earl Grey")[0].arg === "240:Tea: Earl Grey")
ok("timer rejects partial input", CP.parseTimerAction("timer") === null && CP.parseTimerAction("timer 10ms") === null)
ok("rankSettings finds matching control", CP.rankSettings("opacity", [{ tab: "bar", card: "Appearance", label: "Panel opacity", keywords: "alpha" }])[0].kind === "SET")
ok("rankNotes finds matching note", CP.rankNotes("dentist", [{ id: "1", kind: "todo", text: "call dentist", day: "2026-12-14", done: false }])[0].kind === "TODO")
ok("rankWindows filters mapped windows", CP.rankWindows("kitty", [{ title: "kitty ~", class: "kitty", mapped: true, hidden: false, workspace: { id: 2 } }, { title: "hidden", class: "kitty", mapped: false, workspace: { id: 2 } }]).length === 1)
ok("rankAgents orders needs-you first when query empty", CP.rankAgents("", { a1: { address: "a1", state: "working", spaceName: "s1" }, a2: { address: "a2", state: "needs", spaceName: "s2" } })[0].payload.address === "a2")

const launcherSrc = readFileSync(join(root, "modules/Launcher.qml"), "utf8")
const provSrc = readFileSync(join(root, "modules/launcher/LauncherProviders.qml"), "utf8")
ok("Launcher.qml <= 350 lines", launcherSrc.split("\n").length <= 350, launcherSrc.split("\n").length)
ok("LauncherProviders.qml <= 350 lines", provSrc.split("\n").length <= 350, provSrc.split("\n").length)
ok("LauncherProviders zero hex & literal font sizes", !/#[0-9A-Fa-f]{3,8}\b/.test(provSrc) && !/font\.pixelSize\s*:\s*\d/.test(provSrc))

// Real Qt QV4 offscreen runtime test for CommandPalette.js + LauncherProviders.qml
const dir = mkdtempSync(join(tmpdir(), "cmd-pal-check-"))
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
import qs.modules.launcher
import "./modules/launcher/CommandPalette.js" as CP

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    QtObject {
        id: mock
        property string query: ""
        property bool clipMode: false
    }

    LauncherProviders { id: prov; launcher: mock }

    Timer {
        interval: 200; running: true
        onTriggered: {
            const pAct = CP.parsePrefix("   > dnd")
            if (!pAct || pAct.mode !== "actions" || pAct.term !== "dnd") { root.fail("parsePrefix leading whitespace > dnd"); return }
            if (CP.parsePrefix("firefox") !== null) { root.fail("parsePrefix normal query"); return }
            const pAdd = CP.parsePrefix("n+ buy milk")
            if (!pAdd || pAdd.mode !== "noteAdd" || pAdd.term !== "buy milk") { root.fail("parsePrefix n+"); return }
            if (CP.parsePrefix("n todo")?.mode !== "notes") { root.fail("parsePrefix n"); return }
            if (CP.parsePrefix("w zen")?.mode !== "windows") { root.fail("parsePrefix w"); return }
            if (CP.parsePrefix("a claude")?.mode !== "agents") { root.fail("parsePrefix a"); return }
            if (CP.parsePrefix("t shot")?.mode !== "timeline") { root.fail("parsePrefix t"); return }
            if (prov.rows("") !== null || prov.rows("firefox") !== null) { root.fail("prov.rows should return null for empty/normal queries"); return }
            const actRows = prov.rows("> gaming")
            if (!actRows || actRows.length === 0) { root.fail("prov.rows > gaming empty"); return }
            const flow = prov.rows("> flow currents")[0]
            const glyph = prov.rows("> glyph spiral")[0]
            if (glyph?.action !== "inkGlyph" || glyph.arg !== "spiral") return root.fail("glyph spiral")
            if (flow?.action !== "backdrop" || flow.arg !== "vortex") return root.fail("flow currents")
            const timer = prov.rows("> focus 12m tea")[0]
            if (timer?.kind !== "TIMER" || timer.action !== "timer" || timer.arg !== "12:tea") return root.fail("focus 12m tea")
            const clock = prov.rows("> widget clock")[0]
            if (clock?.action !== "widgetAdd" || clock.arg !== "clock") return root.fail("widget clock")
            const herdrW = prov.rows("> widget herdr")[0]
            if (herdrW?.action !== "widgetAdd" || herdrW.arg !== "herdr") return root.fail("widget herdr")
            const preset = prov.rows("> widgets creator")[0]
            if (preset?.action !== "widgetPreset" || preset.arg !== "creator") return root.fail("widgets creator")
            const addRows = prov.rows("n+ hello")
            if (!addRows || addRows[0]?.palette !== "noteAdd") { root.fail("prov.rows n+ hello"); return }
            const tlRows = prov.rows("t shot")
            if (!tlRows || tlRows[0]?.palette !== "timeline") { root.fail("prov.rows t shot"); return }
            const calc = prov.rows("= 21 * 2")
            if (calc?.[0]?.palette !== "calc" || calc[0].name !== "42" || calc[0].payload?.copy !== "42") return root.fail("prov.rows = 21 * 2")
            if (prov.rows("= 2 *")?.[0]?.kind !== "INFO") return root.fail("prov.rows = 2 * should be INFO")
            if (prov.rows("=")?.[0]?.palette !== "calc") return root.fail("prov.rows = prompt row")
            const emo = prov.rows(": rocket")
            if (emo?.[0]?.palette !== "emoji" || emo[0].payload?.glyph !== "🚀") return root.fail("prov.rows : rocket")
            console.log("CHECK_OK command-palette-qt")
            Qt.quit()
        }
    }
}
`)
    const env = Object.assign({}, process.env, {
        QT_QPA_PLATFORM: "offscreen",
        XDG_RUNTIME_DIR: rt,
        XDG_STATE_HOME: st,
        HOME: dir
    })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE

    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l =>
        !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|WARN scene:/i.test(l)
    )
    ok("Qt QV4 CommandPalette & LauncherProviders offscreen check passes with zero TypeError/warnings",
        res.status === 0 && out.includes("CHECK_OK command-palette-qt") && !out.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: out.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`command-palette-check: ${pass}/${pass} checks passed`)
