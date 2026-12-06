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

    property string expandedModKey: ""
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
        const apply = () => ShellState.set("layout", "bars.bottom", Object.assign({}, bottomConfig, { mode, enabled: mode !== "off" }))
        if (mode === "off" && ctx.bar().enabled === false) ctx.risky("Both bars will be hidden", apply)
        else apply()
    }
    readonly property var activeMods: {
        const b = barTab.ctx.bar()
        const out = []
        for (const sec of ["left", "center", "right"]) {
            for (const k of (b[sec] || [])) out.push({ key: k, section: sec, mk: Catalog.keyOf(barTab.ctx.barId, sec, k) })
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
        const arr = (barTab.ctx.bar()[sec] || []).filter(x => x !== k)
        barTab.ctx.setBar(sec, arr)
    }

    // ── pinned apps ────────────────────────────────────────────────────────────────
    readonly property int pinnedCap: Catalog.maxPinnedApps
    function pinnedApps(ov) {
        const shared = ShellState.layout.pinnedApps
        if (Array.isArray(shared)) return Catalog.pinnedApps({ apps: shared })
        return Catalog.pinnedApps(ov)
    }
    function _writePinned(apps) {
        const err = ShellState.set("layout", "pinnedApps", apps)
        if (err) console.warn("chameleon: pinned apps:", err)
    }
    function appLabel(id) {
        const apps = DesktopEntries.applications.values || []
        for (const e of apps) if (e && e.id === id) return e.name
        return id
    }
    function addPinnedApp(mk, ov, id) {
        if (!id) return
        const cur = pinnedApps(ov).slice()
        if (cur.indexOf(id) >= 0 || cur.length >= Catalog.maxPinnedApps) return
        cur.push(id)
        _writePinned(cur)
    }
    function removePinnedApp(mk, ov, id) {
        _writePinned(pinnedApps(ov).filter(x => x !== id))
    }
    function movePinnedApp(mk, ov, id, delta) {
        const cur = pinnedApps(ov).slice()
        const i = cur.indexOf(id)
        if (i < 0) return
        const j = Math.max(0, Math.min(cur.length - 1, i + delta))
        if (i === j) return
        cur.splice(i, 1); cur.splice(j, 0, id)
        _writePinned(cur)
    }
    function pinnedCandidates(ov, query) {
        const q = String(query || "").trim().toLowerCase()
        const taken = pinnedApps(ov)
        const all = DesktopEntries.applications.values || []
        const out = []
        for (const e of all) {
            if (!e || e.noDisplay || !e.id || !e.name) continue
            if (taken.indexOf(e.id) >= 0) continue
            if (q && e.name.toLowerCase().indexOf(q) < 0 && e.id.toLowerCase().indexOf(q) < 0) continue
            out.push(e)
        }
        out.sort((a, b) => a.name.localeCompare(b.name))
        return out.slice(0, 30)
    }
    function splitModule(key, patch) {
        if (patch.split && ["pill", "notch", "full"].includes(ctx.bar().shape))
            ctx.setBar("shape", "islands")
        ShellState.setModuleMany(key, patch)
    }
    function moveModSection(k, fromSec, toSec) {
        if (fromSec === toSec) return
        const L = ShellState.clone(ShellState.layout)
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

    // BAR = SURFACE · APPEARANCE · MODULES · CLOCK, one section at a time; a themed style only has SURFACE and CLOCK
    SectionChips {
        id: chips
        ctx: barTab.ctx
        tabId: "bar"
        options: barTab.classicBar
            ? [ { v: "surface", t: "SURFACE" }, { v: "appearance", t: "APPEARANCE" }, { v: "modules", t: "MODULES" }, { v: "clock", t: "CLOCK" } ]
            : [ { v: "surface", t: "SURFACE" }, { v: "clock", t: "CLOCK" } ]
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "surface"; chips: chips
        BarSurfaceCard { ctx: barTab.ctx }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "appearance"; chips: chips
        CustomizerCard {
            visible: barTab.classicBar
            title: "Top bar"
            description: "Frameless puts modules directly on the wallpaper. Choose Islands for separate groups or Pill for one rounded bar."
            badge: barTab.topMetrics.shape.toUpperCase() + " · " + ShellState.frameModeOf("top").toUpperCase()
            CustomizerLabel { text: "BAR SHAPE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerPicker {
                options: [ { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" }, { v: "notch", t: "NOTCH" }, { v: "full", t: "FULL" }, { v: "cutout", t: "CUTOUT" }, { v: "pill-only", t: "PILL ONLY" } ]
                current: barTab.topMetrics.shape
                onChose: v => {
                    if (v === "notch" && !(barTab.ctx.bar().notches || []).length)
                        barTab.ctx.setBar("notches", [{ edge: "bottom", pos: 0.5, width: 300, depth: 28, slope: 28, radius: 0 }])
                    barTab.ctx.setBar("shape", v)
                }
            }
            BarAppearance { barId: "top"; frameless: barTab.topMetrics.shape === "frameless" }
            ColumnLayout {
                spacing: 4
                visible: barTab.topMetrics.shape === "cutout" || barTab.topMetrics.shape === "pill-only"
                Layout.fillWidth: true
                TacticalToggle {
                    settingsRow: true
                    label: qsTr("Magnetic lean")
                    checked: ActivityService.magneticLean
                    onToggled: v => ShellState.set("layout", "activityPill.magneticLean", v)
                }
                TacticalToggle {
                    settingsRow: true
                    label: qsTr("Live lyrics")
                    checked: ActivityService.lyricsEnabled
                    onToggled: v => ShellState.set("layout", "activityPill.lyrics", v)
                }
                CustomizerLabel { text: qsTr("ACTIVITY EVENTS"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                Flow {
                    spacing: 4
                    Layout.fillWidth: true
                    Repeater {
                        model: ["music", "notifications", "volume", "charging", "workspace"]
                        delegate: Rectangle {
                            id: evChip
                            required property string modelData
                            readonly property bool active: ActivityService.hasEvent(modelData)
                            implicitWidth: evLbl.implicitWidth + 14
                            implicitHeight: 20
                            radius: 3
                            color: active ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : (evHover.hovered ? Theme.elevated : Theme.base)
                            border.width: 1
                            border.color: active ? Theme.signal : Theme.hairline
                            HoverHandler { id: evHover; blocking: false }
                            TapHandler {
                                onTapped: {
                                    const cur = Array.isArray(ActivityService.events) ? ActivityService.events.slice() : []
                                    const idx = cur.indexOf(evChip.modelData)
                                    if (idx >= 0) cur.splice(idx, 1)
                                    else cur.push(evChip.modelData)
                                    ShellState.set("layout", "activityPill.events", cur)
                                }
                            }
                            Text {
                                id: evLbl
                                anchors.centerIn: parent
                                text: evChip.modelData.toUpperCase()
                                color: evChip.active ? Theme.text : Theme.textSecondary
                                font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold }
                            }
                        }
                    }
                }
                CustomizerSlider {
                    label: qsTr("Event hold time")
                    from: 1000; to: 8000; step: 500
                    displayScale: 1; unit: " ms"
                    value: ActivityService.holdMs
                    Layout.fillWidth: true
                    onMoved: v => ShellState.set("layout", "activityPill.holdMs", Math.round(v))
                }
            }
            CustomizerLabel { text: ShellState.barInFrame("top") ? "EDGE PLACEMENT: FLUSH (" + ShellState.frameModeOf("top").toUpperCase() + ")" : "EDGE PLACEMENT"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerPicker {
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
                    label: "Top visible"; checked: barTab.ctx.bar().enabled !== false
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

        CustomizerCard {
            title: "Bottom bar"
            advanced: true
            visible: barTab.classicBar && Ui.settingsAdvanced   // replaces the card's own advanced gate
            description: "Frameless puts modules directly on the wallpaper. Ruler shows a thin calibration strip, and Dock fills the edge."
            badge: barTab.bottomVisible ? barTab.bottomConfig.mode.toUpperCase() : "OFF"
            CustomizerPicker {
                options: [ { v: "off", t: "OFF" }, { v: "ruler", t: "RULER" }, { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "dock", t: "DOCK" }, { v: "notched", t: "NOTCH" } ]
                current: barTab.bottomVisible ? barTab.bottomConfig.mode : "off"
                onChose: v => barTab.setBottomMode(v)
            }
            BarAppearance {
                barId: "bottom"
                frameless: barTab.bottomMetrics.shape === "frameless"
                visible: barTab.bottomVisible && barTab.bottomConfig.mode !== "ruler"
            }
            CustomizerPicker {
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
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "modules"; chips: chips
        ModuleListCard { visible: barTab.classicBar; tab: barTab }
    }

    SettingsSection {
        ctx: barTab.ctx; tabId: "bar"; settingsSection: "clock"; chips: chips
        ClockCard {}
    }
}
