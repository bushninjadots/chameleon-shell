#!/usr/bin/env node
// settings-bar-check — offscreen smoke for SYS.CFG navigation (map: modules/customizer/SettingsNav.js,
// the one map of the pages). HOME · THEME · BAR · DESKTOP · WINDOWS · PANELS · SYSTEM; BAR opens on
// LAYOUT (5 chips; a themed style trims to LAYOUT + MODULES + SCREEN FRAME); every section shows at least one card; old deep links resolve.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0

// ── SettingsIndex: results the best hit first, wherever it lies; the names people use before a setting's own label ──
{
    const { readFileSync } = await import("node:fs")
    const vm = (await import("node:vm")).default
    const ix = {}
    vm.createContext(ix)
    const strip = s => s.replace(/^\.pragma library.*$/m, "").replace(/^\.import .*$/gm, "")
    vm.runInContext(strip(readFileSync(join(root, "modules/customizer/SettingsNav.js"), "utf8"))
        + "\nvar Nav = { TABS, resolve, normTab, sectionsFor, tabTitle, sectionTitle }", ix)
    const common = vm.createContext({})
    vm.runInContext(strip(readFileSync(join(root, "modules/customizer/SettingsCommon.js"), "utf8")), common)
    ix.Common = common
    vm.runInContext(strip(readFileSync(join(root, "modules/customizer/SettingsIndex.js"), "utf8")), ix)
    // old names keep landing somewhere real
    const want = { "look/desktop": "desktop/wallpaper", "bar/appearance": "bar/layout", "bar/prism": "bar/notch", "windows/effects": "windows/look",
                   "windows/frame": "windows/frames", "system/tools": "system/about", "system/advanced": "system/about", "system/reset": "system/history", hypr: "windows/layout",
                   geometry: "look/shape", theme: "look/", modules: "bar/modules", nonsense: "home/",
                   dock: "desktop/dock", privacy: "system/screen", layout: "home/",
                   "desktop/backdrops": "look/ink", backdrops: "look/ink", "bar/hide": "bar/layout", "bar/clock": "bar/modules", "bar/ink": "bar/style",
                   "bar/visualiser": "bar/modules", inkline: "bar/style", "system/privacy": "system/screen" }   // bare section names: only when one tab has it
    for (const [from, to] of Object.entries(want)) {
        const r = ix.Nav.resolve(from)
        if (r.tab + "/" + r.section !== to) { failed++; console.log("FAIL SettingsNav alias " + from + " -> " + r.tab + "/" + r.section + " (want " + to + ")") }
    }
    // … and the ones whose page became a card name that card, which must exist
    for (const [from, card] of Object.entries({ "bar/hide": "Auto-hide", "bar/clock": "Clock", clock: "Clock", "bar/ink": "Ink line and pictures", "bar/visualiser": "Audio visualiser", "bar/prism": "Prism", privacy: "Activity privacy", "bar/layout": "" })) {
        const r = ix.Nav.resolve(from)
        if (r.card !== card) { failed++; console.log("FAIL SettingsNav card " + from + " -> " + r.card + " (want " + card + ")") }
    }
    if (ix.Nav.TABS.length !== 7 || ix.Nav.TABS.some(t => t.v !== "home" && !t.sections.length)) { failed++; console.log("FAIL SettingsNav tabs") }
    const add = (tab, section, card, label) => ix.add({ tab, section, card, label, kind: "slider", item: { label } })
    add("theme", "motion", "Motion", "Reduced motion")
    add("windows", "effects", "Window effects", "Blur size")
    add("look", "motion", "Motion", "Motion preset")
    add("hypr", "effects", "Window effects", "Blur passes")
    ix.add({ tab: "bar", section: "frame", card: "Screen frame", label: "Screen frame border", kind: "toggle", item: { visible: true }, cardItem: {} })
    ix.add({ tab: "bar", section: "layout", card: "Top bar", label: "Edge placement: held by the screen frame", kind: "picker", item: { visible: true }, cardItem: {} })
    const first = q => (ix.search(q)[0] || {}).label
    const got = [first("blur size"), first("frame border"), first("bar position"), ix.search("frame border").filter(e => e.label === "Screen frame border").length, first("wifi"), first("motion preset")]
    if (JSON.stringify(got) !== JSON.stringify(["Blur size", "Screen frame border", "Bar position", 1, "Wi-Fi", "Motion preset"]) || ix.groupOf({ tab: "theme", section: "motion" }) !== "THEME › MOTION") { failed++; console.log("FAIL SettingsIndex order " + JSON.stringify(got)) }
    else console.log("PASS SettingsIndex order")
}

const dir = mkdtempSync(join(tmpdir(), "settings-bar-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools", "integrations"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.customizer
import qs.modules.customizer.pen
import "modules/customizer/SettingsNav.js" as Nav

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    QtObject {
        id: ctx
        readonly property string barId: "top"
        readonly property var screenNow: Quickshell.screens[0]
        property int risks: 0
        property int countdown: 0
        readonly property int changedCount: 0
        property string lastReset: ""
        function resetDomain(file, label) { lastReset = file }
        function resetPanelPos() {}
        // the host's Hyprland mirrors HyprTab reads (RuntimeCustomizer)
        readonly property int rounding: 4
        readonly property real roundingPower: 2
        readonly property int borderSize: 1
        readonly property string activeBorderRole: "auto"
        readonly property string inactiveBorderRole: "auto"
        readonly property int borderAngle: 0
        function applyHyprBorder(k, role, v) {}
        property string lastPreset: ""
        function previewPreset(name, label) { risky("Apply " + label, () => ShellState.applyPreset(name)); lastPreset = name; countdown = 10 }
        function jumpTo(t, s) { if (s) showSection(t, s); Ui.settingsTab = t }
        function setScreenFrame(on) { ShellState.set("geometry", "bezel.enabled", on) }
        property var sections: ({})
        function sectionOf(t) { return sections[t] || "" }
        function showSection(t, s) { const r = Nav.resolve(t + "/" + s); const m = Object.assign({}, sections); m[r.tab] = r.section || s; sections = m }
        function risky(text, apply) { apply(); risks++ }
        function g(key) { return ShellState.barValue(barId, key) }
        function setG(key, v) { ShellState.set("geometry", "global." + key, v) }
        function bar() { return ShellState.bar(barId) }
        function setBar(key, v) { ShellState.set("layout", "bars." + barId + "." + key, v) }
    }
    FloatingWindow {
        implicitWidth: 420; implicitHeight: 900; visible: true
        Flickable {
            anchors.fill: parent; contentHeight: col.implicitHeight
            ColumnLayout {
                id: col
                width: 400
                BarDecalsTab { id: tab; ctx: ctx }
                LookTab { id: style; ctx: ctx }
                DesktopTab { id: desk; ctx: ctx }
                PanelsTab { id: pans; ctx: ctx }
                HomeTab { id: home; ctx: ctx }
                WindowsTab { id: wins; ctx: ctx }
                SystemTab { id: sys; ctx: ctx }
                Loader {                                 // BAR > MODULES opens a module's settings this way
                    id: late; Layout.fillWidth: true; asynchronous: true
                    sourceComponent: CustomizerPicker { width: late.width; options: ["A", "B", "C", "D", "E"].map(t => ({ v: t, t: t })) }
                }
            }
        }
        Timer {
            interval: 600; running: true
            function kids(item, pred) { for (const c of (item.page || item).children) if (pred(c)) return c; return null }
            function section(item, s) { return kids(item, c => c.settingsSection === s) }
            function chips(item) { return kids(item, c => c.tabId !== undefined && c.options !== undefined && c.current !== undefined) }
            onTriggered: {
                const bc = chips(tab), sc = chips(style)
                if (!bc || !sc) return root.fail("section chips missing")
                if (!late.item || late.item.implicitHeight > 40) return root.fail("a picker built in an async Loader stacks its options: " + (late.item ? late.item.implicitHeight : "none"))
                if (bc.options.length !== 5 || bc.current !== "layout") return root.fail("bar chips " + bc.options.length + " " + bc.current)
                const app = section(tab, "layout"), mods = section(tab, "modules")
                if (!app.visible || mods.visible) return root.fail("only LAYOUT should show first")
                const surf = app.page.children[0]
                if (!surf || surf.title !== "Bar style") return root.fail("BarSurfaceCard missing in LAYOUT: " + (surf ? surf.title : "none"))
                // every section of every tab holds at least one card that shows, and the cards sit where the map says
                Ui.settingsAdvanced = false
                const where = { "bar/notch": "Activity pill", "bar/layout": "Auto-hide", "bar/style": "Ink line and pictures", "bar/modules": "Audio visualiser", "bar/frame": "Screen frame",
                                "desktop/wallpaper": "Wallpaper picker", "desktop/widgets": "Desktop widgets", "desktop/dock": "Ash figure", "look/ink": "Ink ring",
                                "panels/launcher": "Launcher", "panels/control": "Control center", "panels/music": "Inkwell music player",
                                "system/screen": "Activity privacy", "system/start": "Hot corners", "system/history": "Edit history", "system/about": "State folder" }
                const cards = ["Auto-hide", "Clock", "Audio visualiser", "Ink line and pictures", "Prism", "Activity pill", "Activity privacy"]
                for (const t of cards) if (!Ui.settingsCardEntry(t)) return root.fail("no card for the old name of " + t)
                const hosts = { bar: tab, look: style, desktop: desk, panels: pans, system: sys }
                for (const [tid, host] of Object.entries(hosts)) {
                    for (const s of Nav.sectionsFor(tid, true)) {
                        const sec = section(host, s.v)
                        if (!sec) return root.fail("section missing " + tid + "/" + s.v)
                        sec.reveal()                         // a closed section hides its cards (visible is effective visibility)
                        const shown = []
                        for (const c of sec.page.children) if (c.visible !== false && c.title !== undefined) shown.push(c.title)
                        if (!shown.length && !(tid === "bar" && s.v === "notch") && !(tid === "look" && s.v !== "motion")) return root.fail("empty section " + tid + "/" + s.v)
                        const w = where[tid + "/" + s.v]
                        if (w && !kids(sec, c => c.title === w)) return root.fail(tid + "/" + s.v + " should hold " + w + ": " + shown.join(", "))
                    }
                }
                ctx.sections = ({})                          // back to each tab's first section
                function picker(item, label) {
                    if (item.label === label && item.emitChose) return item
                    for (const child of item.children) {
                        const found = picker(child, label)
                        if (found) return found
                    }
                    return null
                }
                const prev = ShellState.layout
                ctx.setBar("shape", "islands")
                ctx.setBar("right", ["volume", "net"])
                const group = picker(section(tab, "style"), "right island background")
                const panel = picker(section(tab, "style"), "Default popout background")
                if (!group || !panel) return root.fail("island controls missing")
                group.emitChose("glass")
                panel.emitChose("tinted")
                if (ShellState.bar("top").islandFills?.right !== "glass" || ShellState.bar("top").popoutFill !== "tinted") return root.fail("island choices did not apply")
                group.emitChose("")
                panel.emitChose("")
                if (ShellState.bar("top").islandFills?.right || ShellState.bar("top").popoutFill) return root.fail("same as bar did not reset")
                ShellState.layout = prev
                bc.pick("modules")
                if (!mods.visible || app.visible) return root.fail("MODULES did not open")
                bc.pick("appearance")
                surf.setStyle("relay")
                if (ShellState.layout.barStyle !== "relay" || ShellState.layout.skin !== "relay") return root.fail("skin does not follow style: " + ShellState.layout.skin)
                if (ShellState.bar("top").enabled !== false) return root.fail("classic top bar not hidden")
                if (bc.options.length !== 3 || bc.current !== "layout" || !app.visible) return root.fail("themed chips should be LAYOUT+MODULES+FRAME and stay on LAYOUT: " + bc.options.length + " " + bc.current)
                surf.put("t", "penBar.height", 80)
                if (ShellState.layout.penBar.height !== 80) return root.fail("penBar.height not written")
                surf.setStyle("classic")
                if (ShellState.layout.skin !== "none" || ShellState.bar("top").enabled !== true || bc.options.length !== 5) return root.fail("classic not restored")
                if (sc.options.length !== 5 || sc.current !== "colours") return root.fail("theme chips " + sc.options.length + " " + sc.current)
                const shapeSec = section(style, "shape")
                if (kids(shapeSec.page.children[0], c => c.title === "Outputs")) return root.fail("duplicate Outputs card still in SHAPE")
                Ui.settingsAdvanced = true
                if (sc.options.length !== 5) return root.fail("THEME should keep 5 chips with ADVANCED")
                const motion = section(style, "motion")
                if (motion.visible) return root.fail("motion open early")
                motion.reveal()
                if (!motion.visible || section(style, "colours").visible) return root.fail("reveal() did not open MOTION")
                if (motion.page.children[0].title !== "Motion") return root.fail("merged motion card: " + motion.page.children[0].title)
                // HOME: Context profile, Looks gallery (12 presets), canonical quick switches
                const gal = kids(home, c => c.title === "Looks")
                if (!gal || gal.everyday.length + gal.themed.length !== 12) return root.fail("Looks gallery should hold 12 presets")
                if (!kids(home, c => c.title === "Context profile")) return root.fail("Context profile missing on HOME")
                if (kids(home, c => c.title === "More")) return root.fail("More card still present")
                gal.preview("neon-noir", "NEON NOIR")
                if (ctx.lastPreset !== "neon-noir" || !gal.live("neon-noir")) return root.fail("gallery preview")
                surf.setStyle("classic")
                const qsCard = kids(home, c => c.title === "Quick switches")
                let rm = null
                const walk = it => { for (const c of it.children) { if (c.section !== undefined && c.label === "Reduced motion") rm = c; else walk(c) } }
                walk(qsCard)
                if (!rm) return root.fail("Reduced motion quick switch missing")
                const before = Theme.reducedMotion
                rm.toggled(!before)
                if (Theme.reducedMotion === before) return root.fail("quick switch did not write theme.reducedMotion")
                rm.toggled(before)
                ctx.jumpTo(rm.tab, rm.section)
                if (Ui.settingsTab !== "look" || ctx.sectionOf("look") !== "motion") return root.fail("jump target " + Ui.settingsTab + "/" + ctx.sectionOf("look"))
                // WINDOWS: LAYOUT · LOOK · BORDERS; jumpTo (old name "effects" included) opens a section without forcing ADVANCED
                const wc = chips(wins)
                if (!wc || wc.options.length !== 3 || wc.current !== "layout") return root.fail("windows chips " + (wc ? wc.options.length + " " + wc.current : "none"))
                const hypr = kids(wins, c => c.chips !== undefined && c.settingsSection === undefined && c.ctx !== undefined)
                const lay = section(hypr, "layout"), eff = section(hypr, "look"), frm = section(hypr, "frames")
                if (!lay || !eff || !frm || !lay.visible || frm.visible || eff.visible) return root.fail("windows sections")
                if (!kids(lay, c => c.title === "Window layout") || !kids(eff, c => c.title === "Window effects")) return root.fail("hypr cards not split into LAYOUT/LOOK")
                if (!kids(frm, c => c.title === "Window frames") || !kids(frm, c => c.title === "Window borders")) return root.fail("BORDERS should hold Window frames and Window borders")
                Ui.settingsAdvanced = false
                ctx.jumpTo("windows", "effects")
                if (Ui.settingsAdvanced || !eff.visible || frm.visible) return root.fail("jumpTo windows/effects " + Ui.settingsAdvanced + " " + eff.visible)
                // SYSTEM: LOCK & PRIVACY · UNDO & RESET · ABOUT; dev cards (Events, Tokens JSON) are advanced
                const yc = chips(sys)
                if (!yc || yc.options.length !== 4 || yc.current !== "screen") return root.fail("system chips " + (yc ? yc.options.length + " " + yc.current : "none"))
                const tools = section(sys, "about")
                for (const t of ["Events", "Tokens JSON", "State folder"]) if (!kids(tools, c => c.title === t)) return root.fail("SYSTEM › ABOUT missing " + t)
                if (!kids(section(sys, "history"), c => c.title === "Reset")) return root.fail("SYSTEM › UNDO & RESET missing Reset")
                if (kids(tools, c => c.title === "Window actions")) return root.fail("Window actions still in SYSTEM › ABOUT")
                if (kids(tools, c => c.title === "Events").visible) return root.fail("Events should hide unless ADVANCED is on")
                console.log("CHECK_OK settings-bar risks=" + ctx.risks)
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
    const pass = out.includes("CHECK_OK settings-bar") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL settings-bar smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS settings-bar smoke")
    if (process.env.SETTINGS_BAR_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
