pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import qs.modules.customizer.pen
import "../bar/BarGeometry.js" as BarGeometry
import "../bar/ModuleCatalog.js" as Catalog
import "../bar/PillStyle.js" as Pill
import "SettingsNav.js" as Nav

ColumnLayout {
    id: barTab
    required property var ctx
    readonly property string settingsTab: "bar"
    Layout.fillWidth: true
    spacing: 16

    property string expandedModKey: Ui.settingsFocusModule
    Connections {
        target: Ui
        function onSettingsFocusModuleChanged() { if (Ui.settingsFocusModule) barTab.expandedModKey = Ui.settingsFocusModule }
    }
    property string motionBarId: "top"
    // the bar the motion cards (Auto-hide, Notch motion, Notch text) edit, and whether it can morph a notch
    readonly property bool motionHasNotches: {
        const b = barTab.motionBar(), isBot = barTab.motionBarId === "bottom"
        return isBot ? (b.mode === "notched") : (b.shape === "notch" || b.attach === "center-flush")
    }
    readonly property bool motionCanMorph: {
        const bar = barTab.motionBar(), id = barTab.motionBarId
        const metrics = BarGeometry.metrics(bar, id === "bottom", {}, ShellState.barInFrame(id))
        return metrics.active && !metrics.ruler && ShellState.frameModeOf(id) !== "tabs"
            && (metrics.shape === "notch" || metrics.attach === "center-flush"
                || ["left", "center", "right"].some(section => (bar[section] || []).some(key =>
                    (ShellState.layout.moduleOverrides?.[id + "." + section + "." + key] || {}).attach === "notch")))
    }
    function selectMotionBar(id) {
        if (barTab.motionBarId === id) return
        Ui.previewBarReveal = false
        Ui.previewNotch = false
        barTab.motionBarId = id
    }

    readonly property var allModKeys: Catalog.keys()
    function modLabel(k) {
        if (k === "expander") return "FOLDING GROUP"
        if (ShellState.isExpanderKey(k)) return "FOLDING GROUP #" + k.split("_")[1]
        return Catalog.label(k)
    }
    function motionBar() { return ShellState.bar(motionBarId) }
    function setMotionBar(sub, key, val) { ShellState.set("layout", "bars." + motionBarId + "." + sub + "." + key, val) }
    function toggleMotionEvent(sub, ev) {
        const cfg = (motionBar()[sub] || {})
        const cur = Array.isArray(cfg.peekOnEvents) ? cfg.peekOnEvents.slice() : []
        const i = cur.indexOf(ev)
        if (i >= 0) cur.splice(i, 1); else cur.push(ev)
        setMotionBar(sub, "peekOnEvents", cur)
    }
    function toggleExpEvent(mk, ov, ev) {
        const cur = Array.isArray(ov.peekOnEvents) ? ov.peekOnEvents.slice() : []
        const i = cur.indexOf(ev)
        if (i >= 0) cur.splice(i, 1); else cur.push(ev)
        ShellState.setModule(mk, "peekOnEvents", cur)
    }
    // Bar style (BAR › LAYOUT) decides which cards apply: the classic-bar cards edit a bar that a themed style hides
    readonly property bool classicBar: (ShellState.layout.barStyle || "classic") === "classic"
    readonly property var topMetrics: BarGeometry.metrics(ctx.bar(), false, ShellState.screenProfile(ctx.screenNow?.name || ""), ShellState.barInFrame("top"))
    readonly property var bottomMetrics: BarGeometry.metrics(bottomConfig, true, {}, ShellState.barInFrame("bottom"))
    readonly property var bottomConfig: ShellState.bar("bottom")
    readonly property bool bottomVisible: bottomConfig.enabled !== false && (bottomConfig.mode || "off") !== "off"
    function setBottomMode(mode) {
        // two leaves, not the assembled bars.bottom object: a whole-object write makes the picker's ↺ adopt
        // "bars.bottom" and reset height / attach / notches / reveal along with the mode
        const apply = () => {
            ShellState.set("layout", "bars.bottom.mode", mode)
            ShellState.set("layout", "bars.bottom.enabled", mode !== "off")
        }
        if (mode === "off" && ctx.bar().enabled === false) ctx.risky("Both bars will be hidden", apply)
        else apply()
    }
    // ── MODULES: the bar (or the corners) whose modules are listed ──
    property string modulesOn: "top"
    readonly property bool onCorners: barTab.modulesOn === "corners"
    readonly property var modulesBar: barTab.onCorners ? ({}) : ShellState.bar(barTab.modulesOn)
    readonly property var modulePlaces: [{ v: "top", t: qsTr("Top bar") }, { v: "bottom", t: qsTr("Bottom bar") }, { v: "left", t: qsTr("Left bar") }, { v: "right", t: qsTr("Right bar") }]
        .filter(o => o.v === "top" || barTab.barOn(o.v)).concat([{ v: "corners", t: qsTr("Corners") }])
    onModulePlacesChanged: if (!barTab.modulePlaces.some(o => o.v === barTab.modulesOn)) barTab.modulesOn = "top"
    onExpandedModKeyChanged: {                                    // opened from the live editor: show the list it is in
        const at = Catalog.parseKey(barTab.expandedModKey)
        if (at) barTab.modulesOn = at.corner ? "corners" : at.barId
    }
    function barOn(id) { const b = ShellState.bar(id); return Object.keys(b).length > 0 && b.enabled !== false && !(id === "bottom" && (b.mode || "off") === "off") }
    readonly property var activeMods: {
        const out = [], id = barTab.modulesOn
        const add = (keys, sec) => { for (const k of (keys || [])) out.push({ key: k, section: sec, mk: Catalog.keyOf(id, sec, k) }) }
        if (barTab.onCorners) { for (const c of Catalog.cornerIds) add((ShellState.layout.corners || {})[c], c); return out }
        for (const sec of Catalog.sectionsFor(id)) add(barTab.modulesBar[sec], sec)
        const bays = barTab.modulesBar.notches || []             // a notch's modules live under "notch<i>" (Catalog.locate/keyOf)
        for (let i = 0; i < bays.length; i++) add(bays[i].modules, "notch" + i)
        return out
    }
    readonly property var unusedMods: allModKeys.filter(k => !barTab.activeMods.some(m => m.key === k))
    readonly property string addSection: barTab.onCorners ? "br" : Catalog.isVerticalBar(barTab.modulesOn) ? "bottom" : "right"

    function addMod(k) {
        const at = barTab.onCorners ? "corners." + barTab.addSection : "bars." + barTab.modulesOn + "." + barTab.addSection
        const arr = ((barTab.onCorners ? ShellState.layout.corners || {} : barTab.modulesBar)[barTab.addSection] || []).slice()
        if (arr.indexOf(k) < 0) ShellState.set("layout", at, arr.concat([k]))
    }
    function removeMod(k, sec) {
        if (barTab.onCorners) { ShellState.set("layout", "corners." + sec, ((ShellState.layout.corners || {})[sec] || []).filter(x => x !== k)); return }
        // a bay module lives in bar.notches[i].modules; bar["notch0"] would be a bogus section array
        if (String(sec).indexOf("notch") === 0) {
            const bay = Number(String(sec).slice(5))
            const bays = ShellState.clone(barTab.modulesBar.notches || [])
            if (bays[bay]) bays[bay].modules = (bays[bay].modules || []).filter(x => x !== k)
            ShellState.set("layout", "bars." + barTab.modulesOn + ".notches", bays)
            return
        }
        ShellState.set("layout", "bars." + barTab.modulesOn + "." + sec, (barTab.modulesBar[sec] || []).filter(x => x !== k))
    }

    function splitModule(key, patch) {
        if (patch.split && ["pill", "notch", "full"].includes(barTab.modulesBar.shape))
            ShellState.set("layout", "bars." + barTab.modulesOn + ".shape", "islands")
        ShellState.setModuleMany(key, patch)
    }
    // one style for many modules, as one undo step; islands of their own need bars made of islands
    function styleAll(keys, patch, reach) {
        if (patch.split) for (const id of (reach === "every" ? Catalog.barIds : [barTab.modulesOn]))
            if (["pill", "notch", "full"].includes(ShellState.bar(id).shape)) ShellState.set("layout", "bars." + id + ".shape", "islands")
        ShellState.setModules(keys, patch, Pill.patchFor)
    }
    function moveMod(mk, toSec) {
        const at = Catalog.parseKey(mk)
        ShellState.layout = Pill.movePlaced(ShellState.clone(ShellState.layout), mk, toSec)
        ShellState.scheduleSave("layout")
        barTab.expandedModKey = Catalog.keyOf(at.barId || "", toSec, at.key)
    }

    // BAR = LAYOUT · STYLE · MODULES · NOTCH & PILL · SCREEN FRAME (SettingsNav); a themed style keeps LAYOUT, MODULES
    // (just the clock) and SCREEN FRAME
    SectionChips {
        id: chips
        ctx: barTab.ctx
        tabId: "bar"
        options: Nav.sectionsFor("bar", barTab.classicBar)
    }

    SettingsSection {        // which bars there are, their shape, size and place, and when they hide
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "layout"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            BarSurfaceCard { ctx: barTab.ctx }
            TopBarCard { visible: barTab.classicBar; tab: barTab }
            BottomBarCard { visible: barTab.classicBar; tab: barTab }
            AutoHideCard { visible: barTab.classicBar; tab: barTab }
            MonitorProfilePicker { visible: barTab.classicBar }
        }
    }

    SettingsSection {        // how the bars look
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "style"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            ModuleStyleCard { visible: barTab.classicBar; ctx: barTab.ctx }
            BarBackgroundsCard { visible: barTab.classicBar; tab: barTab }
            BarDensityCard { visible: barTab.classicBar; ctx: barTab.ctx }
            InklineCard { visible: barTab.classicBar; ctx: barTab.ctx }
            PenShellCard { ctx: barTab.ctx }
        }
    }

    SettingsSection {        // what is on the bars
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "modules"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            ModuleListCard { visible: barTab.classicBar; tab: barTab }
            ClockCard { open: !barTab.classicBar }
            BarVisualiserCard { visible: barTab.classicBar; ctx: barTab.ctx }
        }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "notch"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            NotchesCard { ctx: barTab.ctx }
            NotchMotionCard { tab: barTab }
            NotchTextCard { visible: barTab.motionHasNotches; tab: barTab }
            ActivityPillCard { visible: barTab.classicBar; barShape: barTab.topMetrics.shape }
            PrismCard { visible: barTab.classicBar; ctx: barTab.ctx }
        }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "frame"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            ScreenFrameCard { ctx: barTab.ctx }
        }
    }
}
