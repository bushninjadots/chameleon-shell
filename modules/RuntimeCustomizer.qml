pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.customizer
import "../services/state/StateDiff.js" as SD

// RuntimeCustomizer — slim host for "SYS.CFG // LIVE CUSTOMIZER".
// Sub-tabs live in modules/customizer/: BarDecalsTab, GeometryTab, ThemeTab, FramesTab, HyprTab.
Scope {
    id: root
    readonly property string barId: "top"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }

    // ── shared state & helpers passed to sub-tabs via `ctx: root` ──
    function g(key) { return ShellState.barValue(barId, key) }
    function setG(key, v) {
        const scope = ShellState.sourceOf(barId, "", key) === "bar" ? "bars." + barId : "global"
        ShellState.set("geometry", scope + "." + key, v)
    }
    readonly property var resetDomains: ["theme", "geometry", "layout", "hud", "hypr"]
    function previewPreset(name, label) { risky("Apply " + label + " preset", () => { ShellState.applyPreset(name); Hypr.refreshRuntime() }) }
    function bar() { return ShellState.bar(barId) }
    function setBar(key, v) { ShellState.set("layout", "bars." + barId + "." + key, v) }

    // 10s risky change safety auto-revert
    property var snapshot: null
    property string riskText: ""
    property int countdown: 0
    function risky(text, apply) {
        if (!snapshot) {
            const before = {}
            for (const domain of resetDomains) before[domain] = ShellState.clone(ShellState[domain])
            snapshot = before
        }
        apply()
        let n = 0
        for (const d of ["theme", "geometry", "layout"]) n += SD.count(snapshot[d], ShellState[d])
        riskText = text + (n > 0 ? " · " + n + " VALUES" : "")
        countdown = 10; tick.restart()
    }
    function keep() { snapshot = null; countdown = 0; tick.stop() }
    function revert() {
        if (snapshot) {
            const refreshHypr = JSON.stringify(snapshot.hypr) !== JSON.stringify(ShellState.hypr)
                || JSON.stringify(snapshot.geometry.hyprPersist) !== JSON.stringify(ShellState.geometry.hyprPersist)
            hyprTimer.stop()
            hyprPending = ({})
            for (const domain of resetDomains) {
                ShellState[domain] = snapshot[domain]
                ShellState.scheduleSave(domain)
            }
            if (refreshHypr) Hypr.refreshRuntime()
        }
        keep()
    }
    Timer { id: tick; interval: 1000; repeat: true; onTriggered: { root.countdown--; if (root.countdown <= 0) root.revert() } }

    // Debounced Hyprland runtime options + chameleon-runtime.lua persistence
    property var hyprPending: ({})
    function hypr(name, value) { const p = Object.assign({}, hyprPending); p[name] = value; hyprPending = p; hyprTimer.restart() }
    Timer {
        id: hyprTimer; interval: ShellState.saveDebounceMs
        onTriggered: { Hypr.setOptions(root.hyprPending); Hypr.persist(root.hyprPending); root.hyprPending = ({}) }
    }
    readonly property int gapsOut: Hypr.baselineGaps
    readonly property int gapsIn: Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top")
    readonly property int rounding: Number(Hypr.decorationValue("rounding", 4))
    readonly property real roundingPower: Number(Hypr.decorationValue("rounding_power", 2))
    readonly property int borderSize: Number(Hypr.decorationValue("border_size", 1))
    readonly property string activeBorderRole: ((ShellState.geometry || {}).hyprBorder || {}).active || "auto"
    readonly property string inactiveBorderRole: ((ShellState.geometry || {}).hyprBorder || {}).inactive || "auto"
    readonly property int borderAngle: ((ShellState.geometry || {}).hyprBorder || {}).angle || 0

    function applyHyprBorder(which, role, angle) {
        const hb = Object.assign({ active: activeBorderRole, inactive: inactiveBorderRole, angle: borderAngle }, (ShellState.geometry || {}).hyprBorder || {})
        if (which === "active") hb.active = role
        else if (which === "inactive") hb.inactive = role
        else if (which === "angle") hb.angle = angle
        ShellState.set("geometry", "hyprBorder", hb)

        const key = which === "inactive" ? "general:col:inactive_border" : "general:col:active_border"
        const r = which === "inactive" ? hb.inactive : hb.active
        if (r === "auto") {
            const pending = Object.assign({}, hyprPending)
            delete pending[key]
            hyprPending = pending
            Hypr.persist({ [key]: undefined })
            Hypr.refreshRuntime()
            return
        }
        let val = "rgba(00000000)"
        if (r !== "none") {
            const c1 = Theme.namedColor(r, Theme.signal)
            const a1 = which === "inactive" ? 0.35 : 0.93
            val = (which !== "inactive" && hb.angle > 0)
                ? Hypr.borderGradient([Hypr.colorRgba(c1, a1), Hypr.colorRgba(Theme.hairline, 0.55)], Math.round(hb.angle))
                : Hypr.colorRgba(c1, a1)
        }
        hypr(key, val)
    }

    // Normalize legacy tab names seamlessly
    readonly property int changedCount: ShellState.diffCount("theme") + ShellState.diffCount("geometry") + ShellState.diffCount("layout")
    function resetDomain(file, label) { risky("Reset " + label, () => ShellState.resetDomain(file)) }

    // four plain tabs; old names (and search entries from the sub-tabs) map onto them
    // section chips: the open section per tab (in memory; a tab with no entry opens its first section)
    property var sections: ({})
    function sectionOf(tab) { return root.sections[tab] || "" }
    function showSection(tab, s) { const m = Object.assign({}, root.sections); m[tab] = s; root.sections = m }
    // HOME quick switches: open a control's tab + section (search turns ADVANCED on only when it lands on an advanced card)
    function scrollTop() { if (panelLoader.item) panelLoader.item.scrollTop() }
    function jumpTo(tab, s) {
        if (s) root.showSection(tab, s)
        Ui.settingsTab = tab
        if (panelLoader.item) panelLoader.item.scrollTop()
    }
    // the screen frame switch, shared by HOME and WINDOWS › Screen frame so both write the same keys
    function setScreenFrame(on) {
        const bz = (ShellState.geometry || {}).bezel || {}
        ShellState.set("geometry", "bezel.mode", on ? (bz.mode && bz.mode !== "off" ? bz.mode : "solid") : "off")
        ShellState.set("geometry", "bezel.enabled", on)
        if (on && !(Number(bz.width) > 0)) ShellState.set("geometry", "bezel.width", 12)
    }

    function normTab(t) {
        if (t === "modules" || t === "bar" || t === "geometry") return "bar"
        if (t === "theme" || t === "look" || t === "style" || t === "pen") return "look"
        if (t === "hyprland" || t === "hypr" || t === "hud" || t === "frames" || t === "windows") return "windows"
        if (t === "system" || t === "lab" || t === "reset") return "system"
        return "home"
    }
    readonly property string activeTab: root.normTab(String(Ui.settingsTab || "home").split("/")[0])
    // deep links: Ui.settingsTab = "windows/layout" (or `cfg open windows/layout`) opens a tab at a section
    Connections {
        target: Ui
        function onSettingsTabChanged() {
            const t = String(Ui.settingsTab || ""), i = t.indexOf("/")
            if (i <= 0) return
            root.showSection(root.normTab(t.slice(0, i)), t.slice(i + 1))
            Ui.settingsTab = t.slice(0, i)
        }
    }

    IpcHandler {
        target: "cfg"
        function toggle(): void { Ui.settingsOpen = !Ui.settingsOpen }
        function open(tab: string): void {
            if (tab) { Ui.settingsTab = tab; if (panelLoader.item) panelLoader.item.scrollTop() }
            Ui.settingsOpen = true
        }
        function close(): void { Ui.settingsOpen = false }
        function find(q: string): void {
            Ui.settingsQuery = q
            if (panelLoader.item) panelLoader.item.focusSearch(); else root.pendingFocusSearch = true
            Ui.settingsOpen = true
        }
    }

    // the SYS.CFG window is created on its first open and then kept (state, search index, position)
    property bool panelWanted: false
    property bool pendingFocusSearch: false
    Connections { target: Ui; function onSettingsOpenChanged() { if (Ui.settingsOpen) root.panelWanted = true } }
    LazyLoader { id: panelLoader; active: root.panelWanted; SettingsPanel { host: root } }

    AutoRevertToast {
        targetScreen: root.screenNow
        countdown: root.countdown
        riskText: root.riskText
        onKeep: root.keep()
        onRevert: root.revert()
    }
}
