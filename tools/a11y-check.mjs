#!/usr/bin/env node
// a11y-check — can a screen reader name every control, and is every control big enough to hit?
//
//   source     every click / tap area in modules/ and components/, one by one (a11y-scan.mjs): it has a role and a name,
//              or it is marked Accessible.ignored and listed in REPEATS below with the control that has the name.
//              Areas whose size is written as a number are at least 24 px (WCAG 2.2 SC 2.5.8).
//   offscreen  every page of Settings is opened in a real Quickshell without a screen: no control ends up with an empty name.
//              (The Control Center's tree is in audit-sweep-verify.mjs.)
// Neither is a test with a screen reader. That needs the real desktop: docs/TESTING.md.
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join, relative } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram } from "./check-env.mjs"
import { objects, parse, qmlFiles, scanFile, tapAreas } from "./a11y-scan.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const check = (name, ok, detail = "") => { if (!ok) failed++; console.log((ok ? "PASS " : "FAIL ") + name + (ok || !detail ? "" : "\n     " + detail)) }

// ── the scanner itself: it must see what it is meant to see ──
const area = src => tapAreas(parse(src))
check("one labelled control does not cover another in the same file",
    area(`Item { MouseArea { Accessible.role: Accessible.Button; Accessible.name: "a"; onClicked: x() } Item { MouseArea { onClicked: y() } } }`)
        .map(t => t.named).join() === "true,false")
check("a name without a role, or a role without a name, is not enough",
    area(`Item { MouseArea { Accessible.name: "a"; onClicked: x() } Item { TapHandler { onTapped: y() } Accessible.role: Accessible.Button } }`).every(t => !t.named))
check("comments and strings do not count as labels",
    area(`Item { MouseArea { /* Accessible.role: x; Accessible.name: y */ onClicked: { x("}") } } }`).every(t => !t.named))
check("margins widen a hit area", area(`Rectangle { width: 20; height: 20; MouseArea { anchors { fill: parent; margins: -2 } onClicked: x() } }`)[0].width === 24)
check("a small hit area is seen", area(`Rectangle { width: 20; height: 30; MouseArea { anchors.fill: parent; onClicked: x() } }`)[0].width === 20)

// ── panels where the arrows move a highlight while the keyboard stays in one place: they say what is chosen ──
for (const f of ["PowerMenu", "PrivacyPanel", "SetupsSheet", "TimelineDrawer", "skins/SkinsView", "deck/CommandDeck", "launcher/InkformStage", "launcher/LauncherWindow"])
    check(f + " tells a screen reader what is chosen", /\bSpokenChoice \{/.test(readFileSync(join(root, "modules", f + ".qml"), "utf8")))
check("what is said is never marked ignored: Qt then drops it", !/Accessible\.ignored:/.test(readFileSync(join(root, "components/SpokenChoice.qml"), "utf8")))
check("Escape closes Activity history from every control in it", /Keys\.onEscapePressed: Ui\.timelineOpen = false/.test(readFileSync(join(root, "modules/TimelineDrawer.qml"), "utf8")))

// ── source ──
// Areas without a name of their own, and what a screen reader finds instead. A new one needs a line here.
const REPEATS = {
    "modules/apart/ApartStage.qml": "a press outside the common settings closes them; Escape does the same",
    "modules/bar/PrismFace.qml": "a face's title turns to the next face; the faces' own marks are named",
    "modules/bar/PrismPips.qml": "the count (2/4) turns to the next face; the faces' own marks are named",
    "modules/bento/BentoHeader.qml": "middle click on the context chip, whose name says so",
    "modules/customizer/QuickSwitch.qml": "the switch below it",
    "modules/deck/DeckChainEdit.qml": "puts the cursor in the text field around it",
    "modules/essentials/PolkitDialog.qml": "click outside to cancel; Escape and the Cancel button do the same",
    "modules/essentials/TaskManagerDrawer.qml": "click outside to close; Escape does the same",
    "modules/launcher/InkformStage.qml": "click outside to close; Escape does the same",
    "modules/notes/NotesCapture.qml": "puts the cursor in the text field on it",
    "modules/notes/NotesPage.qml": "click beside the menu to close it",
    "modules/overview/canvas/CanvasCard.qml": "the card it covers",
    "modules/visuals/VisualsScreen.qml": "wakes the controls; the keys and the buttons in them do the rest",
    "modules/wallpaper/InkplateStage.qml": "click outside to close, the picker and its options; Escape does the same",
    "modules/wallpaper/ProceduralWallpaper.qml": "the two halves above it are named",
    "modules/wallpaper/StudioCard.qml": "the card it covers"
}
const files = qmlFiles(join(root, "modules"), join(root, "components"))
const all = files.flatMap(scanFile).map(t => ({ ...t, file: relative(root, t.file) }))
const at = t => t.file + ":" + t.line
check("the scan found the shell's controls", all.length > 200, "only " + all.length)

// a reusable control may leave the name to whoever uses it; then every use must give one
const reusable = [...new Set(all.filter(t => t.nameless).map(t => t.file))]
const unnamedUses = reusable.flatMap(f => {
    const type = f.replace(/^.*\//, "").replace(".qml", "")
    return files.flatMap(p => objects(p, type).filter(o => !/\bAccessible\.name\b/.test(o.own)).map(o => relative(root, p) + ":" + o.line + " " + type))
})
const unnamed = all.filter(t => !t.named && !t.ignored && !t.secondary && !t.nameless).map(at)
check("every click area has a role and a name, or repeats a control that has", !unnamed.length, unnamed.join("\n     "))
check("every use of a reusable control gives it a name", !unnamedUses.length, unnamedUses.join("\n     "))
const repeats = all.filter(t => t.ignored && !t.named)
check("every area without a name is accounted for", repeats.every(t => REPEATS[t.file]), repeats.filter(t => !REPEATS[t.file]).map(at).join("\n     "))
check("no account is left over", Object.keys(REPEATS).every(f => repeats.some(t => t.file === f)), Object.keys(REPEATS).filter(f => !repeats.some(t => t.file === f)).join(", "))
const small = all.filter(t => (t.width !== null && t.width < 24) || (t.height !== null && t.height < 24))
check("no hit area is smaller than 24 px", !small.length, small.map(t => `${at(t)} ${t.width ?? "?"}×${t.height ?? "?"}`).join("\n     "))
const sized = all.filter(t => t.width !== null || t.height !== null).length
console.log(`NOTE source: ${all.length} click areas, ${all.filter(t => t.named).length} named, ${repeats.length} repeat a named control, `
    + `${all.filter(t => t.secondary).length} middle / right click only; ${sized} have a size in the source, the others follow their content and are not measured here`)

// ── offscreen ──
if (!hasProgram("quickshell")) console.log("SKIP the pages of Settings: Quickshell is not installed")
else {
    const dir = mkdtempSync(join(tmpdir(), "a11y-check-"))
    try {
        const shell = join(dir, "shell")
        for (const d of [shell, join(dir, "state"), join(dir, "run")]) mkdirSync(d, { recursive: true, mode: 0o700 })
        for (const sub of ["services", "components", "modules", "presets", "tools", "integrations"]) symlinkSync(join(root, sub), join(shell, sub))
        writeFileSync(join(shell, "shell.qml"), SCENE())
        const env = { PATH: process.env.PATH, HOME: dir, LANG: "C.UTF-8", XDG_RUNTIME_DIR: join(dir, "run"), XDG_STATE_HOME: join(dir, "state"),
            CHAMELEON_STATE_DIR: join(dir, "state"), DBUS_SESSION_BUS_ADDRESS: "unix:path=/nonexistent", QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "software" }
        const r = spawnSync("quickshell", ["--no-color", "-p", shell], { env, encoding: "utf8", timeout: 40000 })
        const line = (r.stdout + r.stderr).split("\n").find(l => l.includes("A11Y_JSON "))
        check("the pages of Settings open", Boolean(line), (r.stdout + r.stderr).slice(-1500))
        for (const p of line ? JSON.parse(line.replace(/^.*A11Y_JSON /, "")) : []) {
            check(`Settings, ${p.tab}: ${p.count} named controls, none without a name`, p.count >= 5 && !p.bad.length, p.bad.join("\n     "))
        }
    } finally { rmSync(dir, { recursive: true, force: true }) }
}
console.log(failed ? failed + " FAILED" : "ALL A11Y CHECKS PASSED")
process.exit(failed ? 1 : 0)

function SCENE() {
    return `import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.customizer

ShellRoot {
    id: root
    property var rows: []
    property int turn: 0
    readonly property var tabs: ["home", "look", "bar", "desktop", "windows", "panels", "system"]
    // the roles a person acts on; text, groups and pictures may go without
    readonly property var acts: [Accessible.Button, Accessible.CheckBox, Accessible.RadioButton, Accessible.Slider, Accessible.SpinBox, Accessible.EditableText,
                                 Accessible.ComboBox, Accessible.Link, Accessible.PageTab, Accessible.MenuItem, Accessible.ListItem]
    function walk(item, path, out) {
        if (!item) return
        const kind = String(item).replace(/_QML.*|\\(.*/, "")
        const a = item.Accessible
        if (a && !a.ignored && acts.includes(a.role)) {
            const name = String(a.name || "").trim()
            if (name === "" || /undefined|\\[object|%\\d/.test(name)) out.bad.push(path + " > " + kind + " '" + name + "'")
            else out.count++
        }
        for (const c of item.children || []) walk(c, (path + " > " + kind).slice(-160), out)
    }
    QtObject {
        id: hostCtx       // not "ctx": a page would then read its own property of that name
        readonly property string barId: "top"
        readonly property var screenNow: Quickshell.screens[0]
        property int risks: 0
        property int countdown: 0
        readonly property int changedCount: 0
        property string lastReset: ""
        property string lastPreset: ""
        readonly property int rounding: 4
        readonly property real roundingPower: 2
        readonly property int borderSize: 1
        readonly property string activeBorderRole: "auto"
        readonly property string inactiveBorderRole: "auto"
        readonly property int borderAngle: 0
        property var sections: ({})
        function resetDomain(file, label) {}
        function resetPanelPos() {}
        function applyHyprBorder(k, role, v) {}
        function previewPreset(name, label) {}
        function jumpTo(t, s) {}
        function setScreenFrame(on) {}
        function sectionOf(t) { return sections[t] || "" }
        function showSection(t, s) { const m = Object.assign({}, sections); m[t] = s; sections = m }
        function risky(text, apply) {}
        function g(key) { return ShellState.barValue(barId, key) }
        function setG(key, v) {}
        function bar() { return ShellState.bar(barId) }
        function setBar(key, v) {}
    }
    Component { id: home; HomeTab { ctx: hostCtx } }
    Component { id: look; LookTab { ctx: hostCtx } }
    Component { id: bar; BarDecalsTab { ctx: hostCtx } }
    Component { id: desktop; DesktopTab { ctx: hostCtx } }
    Component { id: windows; WindowsTab { ctx: hostCtx } }
    Component { id: panels; PanelsTab { ctx: hostCtx } }
    Component { id: system; SystemTab { ctx: hostCtx } }
    FloatingWindow {
        implicitWidth: 460; implicitHeight: 900; visible: true
        ColumnLayout { width: 440; Loader { id: page; Layout.fillWidth: true } }
    }
    // each page in turn, with all its sections: they are built together, only the open one shows
    Timer {
        interval: 300; repeat: true; running: true
        property bool shown: false
        onTriggered: {
            if (!shown) {
                if (turn >= tabs.length) { console.log("A11Y_JSON " + JSON.stringify(rows)); running = false; Qt.quit(); return }
                page.sourceComponent = ({ home, look, bar, desktop, windows, panels, system })[tabs[turn]]
                shown = true; return
            }
            const out = { tab: tabs[turn], count: 0, bad: [] }
            walk(page.item, "", out)
            rows.push(out); turn++; shown = false
        }
    }
}
`
}
