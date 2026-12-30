#!/usr/bin/env node
// settings-find-check — can people find things in SYS.CFG by typing what they want? Loads all seven tabs offscreen, so every
// card registers in the Ctrl+K index as it does live, then types everyday queries ("lock", "dark mode",
// "hide bar", "visualizer") and checks the FIRST hit lands in the tab › section that holds that setting.
// Every name in SettingsCommon.js must lead to a setting that is there.
// Map: modules/customizer/SettingsNav.js; search: modules/customizer/SettingsIndex.js (synonyms, word matches, section names).
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
// query -> the group (TAB › SECTION, or a tab) its first hit must sit in; an array accepts any of them
const EXPECT = {
    "cursor size": "SYSTEM › START & MOUSE",
    "mouse size": "SYSTEM › START & MOUSE",
    "bigger cursor": "SYSTEM › START & MOUSE",
    "cursor theme": "SYSTEM › START & MOUSE",
    "pointer": "SYSTEM › START & MOUSE",
    "autostart": "SYSTEM › START & MOUSE",
    "startup apps": "SYSTEM › START & MOUSE",
    "start with the computer": "SYSTEM › START & MOUSE",
    "hot corners": "SYSTEM › START & MOUSE",
    "screen corner": "SYSTEM › START & MOUSE",
    "lock": "SYSTEM › LOCK & PRIVACY",
    "screen lock": "SYSTEM › LOCK & PRIVACY",
    "lock screen time": "SYSTEM › LOCK & PRIVACY",
    "suspend": "SYSTEM › LOCK & PRIVACY",
    "sleep": "SYSTEM › LOCK & PRIVACY",
    "dim screen": "SYSTEM › LOCK & PRIVACY",
    "wallpaper": [
        "OPENS IT",
        "DESKTOP › WALLPAPER",
        "HOME"
    ],
    "change wallpaper": [
        "OPENS IT",
        "DESKTOP › WALLPAPER",
        "HOME"
    ],
    "blur": [
        "WINDOWS › LOOK",
        "HOME"
    ],
    "gaps": "WINDOWS › LOOK",
    "window glow": "WINDOWS › BORDERS",
    "rounded corners": "THEME › CORNERS & GLASS",
    "corner": "THEME › CORNERS & GLASS",
    "transparency": "THEME › CORNERS & GLASS",
    "opacity": "THEME › CORNERS & GLASS",
    "dark mode": "THEME › COLOURS & TEXT",
    "light mode": "THEME › COLOURS & TEXT",
    "colors": "THEME › COLOURS & TEXT",
    "accent color": "THEME › COLOURS & TEXT",
    "animation speed": "WINDOWS › LOOK",
    "reduced motion": [
        "THEME › MOTION",
        "HOME"
    ],
    "hide bar": "BAR › LAYOUT",
    "autohide": "BAR › LAYOUT",
    "clock format": "BAR › MODULES",
    "24h": "BAR › MODULES",
    "timezone": "BAR › MODULES",
    "visualiser": [
        "BAR › MODULES",
        "HOME"
    ],
    "visualizer": [
        "BAR › MODULES",
        "HOME"
    ],
    "notch": "BAR › NOTCH & PILL",
    "pill": "BAR › NOTCH & PILL",
    "bar height": "BAR › LAYOUT",
    "bar position": "BAR › LAYOUT",
    "bottom bar": "BAR › LAYOUT",
    "second monitor": "BAR › LAYOUT",
    "add module": "BAR › MODULES",
    "modules": "BAR › MODULES",
    "dock": "DESKTOP › DOCK, PET & ASH",
    "pet": [
        "DESKTOP › DOCK, PET & ASH",
        "HOME"
    ],
    "widgets": "DESKTOP › WIDGETS",
    "launcher": "PANELS › LAUNCHER",
    "control center": "PANELS › CONTROL CENTER",
    "music": "PANELS › MUSIC",
    "tiling": "WINDOWS › LAYOUT",
    "dwindle": "WINDOWS › LAYOUT",
    "window border": "WINDOWS › BORDERS",
    "shadow": "THEME › SHADOWS",
    "window frame": "WINDOWS › BORDERS",
    "screen frame": "BAR › SCREEN FRAME",
    "reset": "SYSTEM › UNDO & RESET",
    "undo": "SYSTEM › UNDO & RESET",
    "privacy": "SYSTEM › LOCK & PRIVACY",
    "tracking": "SYSTEM › LOCK & PRIVACY",
    "glass": "THEME › CORNERS & GLASS",
    "liquid glass": "WINDOWS › LOOK",
    "theme": "THEME",
    "overview": "THEME › INK",
    "translation": "PANELS › LAUNCHER",
    "gaming": "HOME",
    "ink": "THEME › INK",
    "ink line": "BAR › STYLE",
    "ash": "DESKTOP › DOCK, PET & ASH",
    "font": "THEME › COLOURS & TEXT",
    "text size": "THEME › COLOURS & TEXT",
    "stepped": ["BAR › STYLE", "THEME › CORNERS & GLASS", "WINDOWS › BORDERS"],
    "night light": "THEME › COLOURS & TEXT",
    "keyboard shortcuts": "SYSTEM › ABOUT",
    "update": "SYSTEM › ABOUT",
    "version": "SYSTEM › ABOUT",
    "language": "SYSTEM › ABOUT",
    "temperature units": "BAR › MODULES",
    "weather": "BAR › MODULES",
    "scrolling": "WINDOWS › LAYOUT",
    "screen frame border": "BAR › SCREEN FRAME",
    "frame border": "BAR › SCREEN FRAME",
    "bar border": "BAR › STYLE",
    "bar transparency": "THEME › CORNERS & GLASS",
    "window corners": "WINDOWS › LOOK",
    "tray": "BAR › MODULES",
    "date format": "BAR › MODULES",
    "screen off": "SYSTEM › LOCK & PRIVACY",
    "wifi": "CONTROL CENTER",
    "resolution": "DISPLAYS",
    "game mode": "HOME"
}

const ctx = "    QtObject {\n        id: hostCtx\n        readonly property string barId: \"top\"\n        readonly property var screenNow: Quickshell.screens[0]\n        property int risks: 0\n        property int countdown: 0\n        readonly property int changedCount: 0\n        property string lastReset: \"\"\n        function resetDomain(file, label) { lastReset = file }\n        function resetPanelPos() {}\n        // the host's Hyprland mirrors HyprTab reads (RuntimeCustomizer)\n        readonly property int rounding: 4\n        readonly property real roundingPower: 2\n        readonly property int borderSize: 1\n        readonly property string activeBorderRole: \"auto\"\n        readonly property string inactiveBorderRole: \"auto\"\n        readonly property int borderAngle: 0\n        function applyHyprBorder(k, role, v) {}\n        property string lastPreset: \"\"\n        function previewPreset(name, label) { risky(\"Apply \" + label, () => ShellState.applyPreset(name)); lastPreset = name; countdown = 10 }\n        function jumpTo(t, s) { if (s) showSection(t, s); Ui.settingsTab = t }\n        function setScreenFrame(on) { ShellState.set(\"geometry\", \"bezel.enabled\", on) }\n        property var sections: ({})\n        function sectionOf(t) { return sections[t] || \"\" }\n        function showSection(t, s) { const r = Nav.resolve(t + \"/\" + s); const m = Object.assign({}, sections); m[r.tab] = r.section || s; sections = m }\n        function risky(text, apply) { apply(); risks++ }\n        function g(key) { return ShellState.barValue(barId, key) }\n        function setG(key, v) { ShellState.set(\"geometry\", \"global.\" + key, v) }\n        function bar() { return ShellState.bar(barId) }\n        function setBar(key, v) { ShellState.set(\"layout\", \"bars.\" + barId + \".\" + key, v) }\n    }\n\n"
const qml = `import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.customizer
import qs.modules.customizer.pen
import "modules/customizer/SettingsNav.js" as Nav
import "modules/customizer/SettingsIndex.js" as SettingsIndex
import "modules/customizer/SettingsCommon.js" as Common

ShellRoot {
    id: root
${ctx}
    FloatingWindow {
        implicitWidth: 700; implicitHeight: 900; visible: true
        Flickable { anchors.fill: parent; contentHeight: col.implicitHeight
            ColumnLayout {
                id: col
                width: 660
                HomeTab { ctx: hostCtx }
                LookTab { ctx: hostCtx }
                BarDecalsTab { ctx: hostCtx }
                DesktopTab { ctx: hostCtx }
                WindowsTab { ctx: hostCtx }
                PanelsTab { ctx: hostCtx }
                SystemTab { ctx: hostCtx }
            }
        }
        Timer {
            interval: 3000; running: true
            onTriggered: {
                const qs = ${JSON.stringify(Object.keys(EXPECT))}
                const out = {}
                for (const q of qs) out[q] = SettingsIndex.search(q).slice(0, 2).map(e => SettingsIndex.groupOf(e) + " :: " + e.label)
                out[" lost"] = Common.LIST.filter(c => !SettingsIndex.commonEntry(c) || SettingsIndex.search(c.n)[0].label !== c.n).map(c => c.n)
                console.log("FIND_JSON " + JSON.stringify(out))
                Qt.quit()
            }
        }
    }
}
`

const dir = mkdtempSync(join(tmpdir(), "settings-find-"))
let failed = 0
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), qml)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY; delete env.DBUS_SESSION_BUS_ADDRESS; delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync(process.env.QUICKSHELL || "quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 120000 })
    const log = (res.stdout || "") + (res.stderr || "")
    const line = log.split("\n").find(l => l.includes("FIND_JSON "))
    if (!line) { console.log("FAIL settings-find: harness printed no results\n" + log.split("\n").slice(-25).join("\n")); process.exit(1) }
    const got = JSON.parse(line.slice(line.indexOf("FIND_JSON ") + 10))
    if (got[" lost"].length) { failed++; console.log("FAIL common names that do not lead to their setting: " + got[" lost"].join(", ")) }
    for (const [q, want] of Object.entries(EXPECT)) {
        const ok = [].concat(want), first = (got[q] || [])[0] || ""
        const group = first.split(" :: ")[0]
        if (!ok.some(w => group === w || group.startsWith(w + " › "))) { failed++; console.log("FAIL find " + JSON.stringify(q) + " -> " + (first || "nothing") + " (want " + ok.join(" or ") + ")") }
    }
    if (!failed) console.log("PASS settings-find: " + Object.keys(EXPECT).length + " everyday queries land on the right section")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
