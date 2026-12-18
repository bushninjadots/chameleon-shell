pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry
import "../bar/ModuleCatalog.js" as Catalog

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

    readonly property var allModKeys: Catalog.keys()
    function modLabel(k) {
        if (k === "expander") return "EXPANDER"
        if (ShellState.isExpanderKey(k)) return "EXPANDER #" + k.split("_")[1]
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
    // BAR › SURFACE decides which cards apply: the classic-bar cards edit a bar that a themed style hides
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

    // BAR = APPEARANCE · MODULES · PRISM · CLOCK, one section at a time; a themed style only has APPEARANCE and CLOCK
    SectionChips {
        id: chips
        ctx: barTab.ctx
        tabId: "bar"
        options: barTab.classicBar
            ? [ { v: "appearance", t: "APPEARANCE" }, { v: "modules", t: "MODULES" }, { v: "prism", t: "PRISM" }, { v: "clock", t: "CLOCK" } ]
            : [ { v: "appearance", t: "APPEARANCE" }, { v: "clock", t: "CLOCK" } ]
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "appearance"; chips: chips
        BarSurfaceCard { ctx: barTab.ctx }
        CustomizerCard {
            visible: barTab.classicBar
            title: "Top bar"
            description: "Frameless puts modules directly on the wallpaper. Choose Islands for separate groups or Pill for one rounded bar."
            badge: barTab.topMetrics.shape.toUpperCase() + " · " + ShellState.frameModeOf("top").toUpperCase()
            CustomizerLabel { text: "BAR SHAPE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerFlowPicker {
                label: qsTr("Bar shape")
                options: [ { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" }, { v: "notch", t: "NOTCH" }, { v: "full", t: "FULL" }, { v: "cutout", t: "CUTOUT" }, { v: "pill-only", t: "PILL ONLY" } ]
                current: barTab.topMetrics.shape
                onChose: v => {
                    if (v === "notch" && !(barTab.ctx.bar().notches || []).length)
                        barTab.ctx.setBar("notches", [Object.assign({ edge: "bottom" }, Catalog.newNotch)])
                    barTab.ctx.setBar("shape", v)
                }
                // the notch shape also seeds a notch; resetting the shape alone is the honest minimum
                resetAction: () => barTab.ctx.setBar("shape", "islands")
            }
            BarAppearance { barId: "top"; frameless: barTab.topMetrics.shape === "frameless" }
            CustomizerLabel { text: ShellState.barInFrame("top") ? "EDGE PLACEMENT: FLUSH (" + ShellState.frameModeOf("top").toUpperCase() + ")" : "EDGE PLACEMENT"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerPicker {
                label: qsTr("Bar edge placement")
                enabled: !ShellState.barInFrame("top")
                options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
                current: barTab.topMetrics.attach
                onChose: v => barTab.ctx.setBar("attach", v)
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Height"; from: 22; to: 46; step: 1; unit: "px"; displayScale: 1; value: barTab.topMetrics.height; onMoved: v => barTab.ctx.setBar("height", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Outer gap"; enabled: ShellState.frameModeOf("top") !== "fused"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1; value: barTab.ctx.bar().gapsOut !== undefined ? barTab.ctx.bar().gapsOut : 6; onMoved: v => barTab.ctx.setBar("gapsOut", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Split gap"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1; value: barTab.ctx.bar().islandGap !== undefined ? barTab.ctx.bar().islandGap : 8; onMoved: v => barTab.ctx.setBar("islandGap", v) }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 10
                TacticalToggle { settingsRow: true;
                    label: "Top bar"; checked: barTab.ctx.bar().enabled !== false
                    onToggled: on => {
                        const botOff = !barTab.bottomVisible
                        if (!on && botOff) barTab.ctx.risky("Both top & bottom bars disabled", () => barTab.ctx.setBar("enabled", false))
                        else barTab.ctx.setBar("enabled", on)
                    }
                }
                TacticalToggle { settingsRow: true;
                    label: "Reserve edge"; enabled: !ShellState.barInFrame("top"); checked: barTab.ctx.bar().exclusiveZone !== false
                    onToggled: on => on ? barTab.ctx.setBar("exclusiveZone", true) : barTab.ctx.risky("Exclusive zone disabled", () => barTab.ctx.setBar("exclusiveZone", false))
                }
            }
        }

        ActivityPillCard { visible: barTab.classicBar; barShape: barTab.topMetrics.shape }
        BarExtrasCard  { visible: barTab.classicBar; ctx: barTab.ctx }
        CustomizerCard {
            title: "Bottom bar"
            advanced: true
            visible: barTab.classicBar && Ui.settingsAdvanced   // replaces the card's own advanced gate
            description: "Frameless puts modules directly on the wallpaper. Ruler shows a thin calibration strip, and Dock fills the edge."
            badge: barTab.bottomVisible ? barTab.bottomConfig.mode.toUpperCase() : "OFF"
            CustomizerPicker {
                label: qsTr("Bottom bar mode")
                settingFile: "layout"; settingPath: "bars.bottom.mode"
                options: [ { v: "off", t: "OFF" }, { v: "ruler", t: "RULER" }, { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "dock", t: "DOCK" }, { v: "notched", t: "NOTCH" } ]
                current: barTab.bottomVisible ? barTab.bottomConfig.mode : "off"
                onChose: v => barTab.setBottomMode(v)
                // mode + enabled travel together ("off" also disables the bar)
                resetAction: () => barTab.setBottomMode("off")
            }
            BarAppearance {
                barId: "bottom"
                frameless: barTab.bottomMetrics.shape === "frameless"
                visible: barTab.bottomVisible && barTab.bottomConfig.mode !== "ruler"
            }
            CustomizerPicker {
                label: qsTr("Bottom bar edge placement")
                visible: barTab.bottomVisible && barTab.bottomConfig.mode !== "ruler"
                enabled: !ShellState.barInFrame("bottom")
                options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
                current: barTab.bottomMetrics.attach
                onChose: v => ShellState.set("layout", "bars.bottom.attach", v)
            }
            RowLayout {
                visible: barTab.bottomVisible
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Height"; from: barTab.bottomConfig.mode === "dock" ? 26 : 18; to: barTab.bottomConfig.mode === "ruler" ? 28 : 46; step: 1; unit: "px"; displayScale: 1
                                   value: barTab.bottomMetrics.height; onMoved: v => ShellState.set("layout", "bars.bottom.height", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Outer gap"; enabled: barTab.bottomConfig.mode !== "ruler" && ShellState.frameModeOf("bottom") !== "fused"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                   value: ShellState.bar("bottom").gapsOut !== undefined ? Number(ShellState.bar("bottom").gapsOut) : 6; onMoved: v => ShellState.set("layout", "bars.bottom.gapsOut", v) }
            }
        }
        BarMotionCard  { visible: barTab.classicBar; tab: barTab }
        NotchesCard    { ctx: barTab.ctx }
        MonitorProfilePicker { visible: barTab.classicBar }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "modules"; chips: chips
        ModuleStyleCard { visible: barTab.classicBar; ctx: barTab.ctx }
        ModuleListCard { visible: barTab.classicBar; tab: barTab }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "prism"; chips: chips
        PrismCard { visible: barTab.classicBar; ctx: barTab.ctx }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "clock"; chips: chips
        ClockCard {}
    }
}
