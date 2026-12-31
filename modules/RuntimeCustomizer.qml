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
import "../services/state"
import "../services/state/StateDiff.js" as SD
import "../services/state/StateHelpers.js" as SH
import "customizer/SettingsNav.js" as Nav

// RuntimeCustomizer — slim host for "SYS.CFG // LIVE CUSTOMIZER".
// Tabs come from customizer/SettingsNav.js: HomeTab, LookTab, BarDecalsTab, DesktopTab, WindowsTab, PanelsTab, SystemTab.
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
    // IPC preset path: resolve the short alias, apply the bundle, and arm the same 10 s revert unless kept.
    // Lives here because the revert bookkeeping (pendingChanges/countdown) is this component's.
    function applyLook(name, guarded) {
        const alias = { islands: "rounded-islands", minimal: "minimal-islands", neon: "neon-noir" }
        const id = Object.prototype.hasOwnProperty.call(alias, name) ? alias[name] : name
        if (id === "only-shadows") { Shadows.setStyle("shadows"); return "OK" }     // not a bar look: it leaves the bar alone
        let result = ""
        const apply = () => { result = ShellState.applyPreset(id); if (result === "OK") Hypr.refreshRuntime() }
        if (!guarded) { apply(); return result }
        risky("Apply " + id + " preset", apply)
        if (result !== "OK") {   // nothing applied: drop only this entry, keep any earlier pending change's countdown
            pendingChanges = pendingChanges.slice(0, -1)
            if (!pendingChanges.length) keep()
        }
        return result
    }
    function bar() { return ShellState.bar(barId) }
    function setBar(key, v) { ShellState.set("layout", "bars." + barId + "." + key, v) }

    // 10s risky change safety auto-revert. Each risky() call records its own before/after; a revert undoes only the
    // values those calls wrote and that nothing changed since, so other edits made during the countdown are kept.
    property var pendingChanges: []
    property string riskText: ""
    property int countdown: 0
    function captureDomains() {
        const s = {}
        for (const domain of resetDomains) s[domain] = ShellState.clone(ShellState[domain])
        return s
    }
    function risky(text, apply) {
        const before = captureDomains()
        apply()
        pendingChanges = pendingChanges.concat([{ before: before, after: captureDomains() }])
        const first = pendingChanges[0].before
        let n = 0
        for (const d of resetDomains) n += SD.count(first[d], ShellState[d])
        riskText = text + (n > 0 ? " · " + (n === 1 ? qsTr("1 setting") : qsTr("%1 settings").arg(n)) : "")
        countdown = 10; tick.restart()
        trialUndo.hold({ changes: pendingChanges })
    }
    function keep() { pendingChanges = []; countdown = 0; tick.stop(); trialUndo.release() }
    // the shell stopped inside a countdown: finish that revert now, through the same checks as an undo step
    TrialUndo {
        id: trialUndo
        path: ShellState.safeMode ? "" : ShellState.dir + "/pending-revert.json"
        ready: ShellState.allDomainsReady
        onRecovered: json => {
            const doc = JSON.parse(json), changes = Array.isArray(doc.changes) ? doc.changes : []
            let undone = 0
            for (let i = changes.length - 1; i >= 0; i--) for (const domain of root.resetDomains) {
                const b = (changes[i].before || {})[domain], a = (changes[i].after || {})[domain]
                if (!b || !a || SD.count(b, a) === 0) continue
                const now = ShellState[domain], next = SD.revertChange(b, a, ShellState.clone(now))
                if (SD.count(now, next) === 0) continue
                const err = ShellState.applyHistoryDomain(domain, next)
                if (err) console.warn("chameleon: could not undo the trial change after a restart:", domain, err)
                else undone++
            }
            if (!undone) return
            Hypr.refreshRuntime()
            Quickshell.execDetached(["notify-send", "-a", "Chameleon", qsTr("Trial change undone"), qsTr("The shell restarted before you kept it, so your earlier settings are back.")])
        }
    }
    function revert() {
        if (pendingChanges.length > 0) {
            const hyprWas = JSON.stringify([ShellState.hypr, ShellState.geometry.hyprPersist])
            for (let i = pendingChanges.length - 1; i >= 0; i--) {
                const c = pendingChanges[i]
                for (const domain of resetDomains) {
                    if (SD.count(c.before[domain], c.after[domain]) === 0) continue
                    ShellState[domain] = SD.revertChange(c.before[domain], c.after[domain], ShellState.clone(ShellState[domain]))
                    ShellState.scheduleSave(domain)
                }
            }
            if (hyprWas !== JSON.stringify([ShellState.hypr, ShellState.geometry.hyprPersist])) {
                hyprTimer.stop()
                hyprPending = ({})
                Hypr.refreshRuntime()
            }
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
    readonly property int changedCount: ShellState.diffCount("theme") + ShellState.diffCount("geometry") + root.layoutCount() + ShellState.diffCount("hypr")
                                        + ShellState.diffCount("hud") - SD.count(((ShellState.hud || {}).pet || {}).memory, ShellState.defaultHud.pet.memory)   // petting him is not a setting
    // the games button the shell puts on the bar by itself, and the name of the look in use, are not changes of yours
    function layoutCount() {
        const now = ShellState.clone(ShellState.layout), def = ShellState.clone(ShellState.defaultLayout)
        if ((now.games || {}).placed === true) { def.games = Object.assign({}, def.games, { placed: true }); if (SH.gamesOnBar(now)) SH.putGamesOnBar(def) }
        def.look = now.look
        return SD.count(now, def)
    }
    function resetDomain(file, label) {
        risky("Reset " + label, () => {
            const memory = file === "hud" ? ShellState.clone(((ShellState.hud || {}).pet || {}).memory) : null
            ShellState.resetDomain(file)
            if (memory) ShellState.set("hud", "pet.memory", memory)      // the desk pet's memory of you is not a setting
            if (file === "hypr") Hypr.refreshRuntime()
        })
    }

    // tabs and sections come from customizer/SettingsNav.js; old names map onto them there
    // section chips: the open section per tab (in memory; a tab with no entry opens its first section)
    property bool sidebarSections: false
    property var sections: ({})
    property bool leanSections: true          // a page builds only the section that is open; false: all (the search asks)
    property int sectionsBuilding: 0
    function sectionOf(tab) { return root.sections[tab] || "" }
    function showSection(tab, s) {
        const r = Nav.resolve(tab + "/" + s)
        const m = Object.assign({}, root.sections); m[r.tab] = r.section || s; root.sections = m
    }
    // HOME quick switches: open a control's tab + section (search turns ADVANCED on only when it lands on an advanced card)
    function scrollTop() { if (panelLoader.item) panelLoader.item.scrollTop() }
    function resetPanelPos() { if (panelLoader.item) panelLoader.item.resetPos() }
    function jumpTo(tab, s) {
        Ui.settingsTab = s ? tab + "/" + s : tab   // the handler below resolves old names across tabs
        if (panelLoader.item) panelLoader.item.scrollTop()
    }
    // the screen frame switch, shared by HOME and BAR › SCREEN FRAME so both write the same keys
    function setScreenFrame(on) {
        const bz = (ShellState.geometry || {}).bezel || {}
        ShellState.set("geometry", "bezel.mode", on ? (bz.mode && bz.mode !== "off" ? bz.mode : "solid") : "off")
        ShellState.set("geometry", "bezel.enabled", on)
        if (on && !(Number(bz.width) > 0)) ShellState.set("geometry", "bezel.width", 12)
    }

    function normTab(t) { return Nav.normTab(t) }
    readonly property string activeTab: Nav.resolve(Ui.settingsTab || "home").tab
    // deep links and old names: Ui.settingsTab = "windows/layout", "look/desktop" or "hypr" (or `cfg open …`)
    // resolve through SettingsNav to a tab + section; Ui.settingsTab is then left holding the plain tab id
    Connections {
        target: Ui
        function onSettingsTabChanged() {
            const t = String(Ui.settingsTab || "")
            if (!t) return
            const r = Nav.resolve(t)
            if (r.section) root.showSection(r.tab, r.section)
            if (r.card) Ui.settingsJumpCard = r.card
            if (t !== r.tab) Ui.settingsTab = r.tab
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
        // undo this settings session (same as the header's UNDO button); replies with the files it changed
        function undo(): string { const n = ShellState.sessionChanges; root.revertSession(); return n + " change(s) undone" }
        function find(q: string): void {
            Ui.settingsQuery = q
            if (panelLoader.item) panelLoader.item.focusSearch(); else root.pendingFocusSearch = true
            Ui.settingsOpen = true
        }
    }

    // the SYS.CFG window is created on its first open and then kept (state, search index, position)
    property bool panelWanted: false
    property bool pendingFocusSearch: false
    // session undo: one session per open of the window; closing it keeps everything (the model is auto-save)
    Connections {
        target: Ui
        function onSettingsOpenChanged() {
            if (Ui.settingsOpen) { root.panelWanted = true; ShellState.beginEditSession() }
            else ShellState.endEditSession()
        }
    }
    function revertSession() {
        keep()   // the session undo covers the pending risky change too
        const hyprWas = JSON.stringify([ShellState.hypr, ShellState.geometry.hyprPersist])
        ShellState.revertSession()
        if (hyprWas !== JSON.stringify([ShellState.hypr, ShellState.geometry.hyprPersist])) {
            hyprTimer.stop(); hyprPending = ({}); Hypr.refreshRuntime()
        }
    }
    // or built ahead in small pieces, a while after the shell starts, so that first opening does not hold everything up
    property int warmMs: 9000
    Timer { interval: root.warmMs; running: true; onTriggered: if (!panelLoader.active) panelLoader.loading = true }
    LazyLoader { id: panelLoader; active: root.panelWanted; SettingsPanel { host: root } }

    AutoRevertToast {
        targetScreen: root.screenNow
        countdown: panelLoader.item && panelLoader.item.visible && panelLoader.item.whole ? 0 : root.countdown
        riskText: root.riskText
        onKeep: root.keep()
        onRevert: root.revert()
    }
}
