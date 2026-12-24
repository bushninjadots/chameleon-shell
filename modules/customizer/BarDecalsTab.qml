pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import qs.modules.customizer.pen
import "../bar/BarGeometry.js" as BarGeometry
import "../bar/ModuleCatalog.js" as Catalog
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
    readonly property var activeMods: {
        const b = barTab.ctx.bar()
        const out = []
        for (const sec of ["left", "center", "right"]) {
            for (const k of (b[sec] || [])) out.push({ key: k, section: sec, mk: Catalog.keyOf(barTab.ctx.barId, sec, k) })
        }
        // notch bays: a module inside bar.notches[i].modules lives under "notch<i>" (Catalog.locate/keyOf)
        const bays = b.notches || []
        for (let i = 0; i < bays.length; i++) {
            for (const k of (bays[i].modules || [])) out.push({ key: k, section: "notch" + i, mk: Catalog.keyOf(barTab.ctx.barId, "notch" + i, k) })
        }
        return out
    }
    readonly property var unusedMods: {
        const b = barTab.ctx.bar()
        return allModKeys.filter(k => Catalog.locate(b, k, barTab.ctx.barId) === null)   // in no section and no notch bay
    }

    function addMod(k, sec) {
        const target = sec || "right"
        const arr = (barTab.ctx.bar()[target] || []).slice()
        if (arr.indexOf(k) < 0) { arr.push(k); barTab.ctx.setBar(target, arr) }
    }
    function removeMod(k, sec) {
        // a bay module lives in bar.notches[i].modules; bar["notch0"] would be a bogus section array
        if (String(sec).indexOf("notch") === 0) {
            const bay = Number(String(sec).slice(5))
            const bays = ShellState.clone(barTab.ctx.bar().notches || [])
            if (bays[bay]) bays[bay].modules = (bays[bay].modules || []).filter(x => x !== k)
            barTab.ctx.setBar("notches", bays)
            return
        }
        const arr = (barTab.ctx.bar()[sec] || []).filter(x => x !== k)
        barTab.ctx.setBar(sec, arr)
    }

    function splitModule(key, patch) {
        if (patch.split && ["pill", "notch", "full"].includes(ctx.bar().shape))
            ctx.setBar("shape", "islands")
        ShellState.setModuleMany(key, patch)
    }
    function moveModSection(k, fromSec, toSec) {
        if (fromSec === toSec) return
        const L = ShellState.clone(ShellState.layout)
        // out of a notch bay: Catalog.removeFromBay also migrates the "notch<i>" override key to <toSec>
        if (String(fromSec).indexOf("notch") === 0) {
            Catalog.removeFromBay(L, barTab.ctx.barId, k, toSec)
            ShellState.layout = L
            ShellState.scheduleSave("layout")
            return
        }
        const b = L.bars[barTab.ctx.barId]
        b[fromSec] = (b[fromSec] || []).filter(x => x !== k)
        const dst = (b[toSec] || []).slice(); dst.push(k); b[toSec] = dst
        const oldK = Catalog.keyOf(barTab.ctx.barId, fromSec, k), newK = Catalog.keyOf(barTab.ctx.barId, toSec, k)
        if (L.moduleOverrides && L.moduleOverrides[oldK]) {
            L.moduleOverrides[newK] = L.moduleOverrides[oldK]
            delete L.moduleOverrides[oldK]
        }
        ShellState.layout = L
        ShellState.scheduleSave("layout")
    }

    // BAR = LAYOUT · MODULES · NOTCH & PILL · AUTO-HIDE · VISUALISER · CLOCK (SettingsNav); a themed style keeps LAYOUT and CLOCK
    SectionChips {
        id: chips
        ctx: barTab.ctx
        tabId: "bar"
        options: Nav.sectionsFor("bar", barTab.classicBar)
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "layout"; chips: chips
        BarSurfaceCard { ctx: barTab.ctx }
        TopBarCard { visible: barTab.classicBar; tab: barTab }
        BottomBarCard { visible: barTab.classicBar; tab: barTab }
        PenShellCard { ctx: barTab.ctx }
        BarDensityCard { visible: barTab.classicBar; ctx: barTab.ctx }
        ModuleStyleCard { visible: barTab.classicBar; ctx: barTab.ctx }
        MonitorProfilePicker { visible: barTab.classicBar }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "ink"; chips: chips
        InklineCard { visible: barTab.classicBar; ctx: barTab.ctx }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "modules"; chips: chips
        ModuleListCard { visible: barTab.classicBar; tab: barTab }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "notch"; chips: chips
        NotchesCard { ctx: barTab.ctx }
        NotchMotionCard { tab: barTab }
        NotchTextCard { visible: barTab.motionHasNotches; tab: barTab }
        ActivityPillCard { visible: barTab.classicBar; barShape: barTab.topMetrics.shape }
        PrismCard { visible: barTab.classicBar; ctx: barTab.ctx }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "hide"; chips: chips
        AutoHideCard { tab: barTab }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "visualiser"; chips: chips
        BarVisualiserCard { visible: barTab.classicBar; ctx: barTab.ctx }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "clock"; chips: chips
        ClockCard {}
    }
}
