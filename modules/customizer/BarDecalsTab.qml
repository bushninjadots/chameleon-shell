pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry

ColumnLayout {
    id: barTab
    required property var ctx
    Layout.fillWidth: true
    spacing: 7

    property string expandedModKey: ""
    property string motionBarId: "top"

    readonly property var modNames: ({
        workspaces: "WORKSPACES", clock: "CLOCK", net: "NET", volume: "VOLUME", sysstatus: "SYS.STATUS",
        cpumem: "CPU / MEM", settings: "SETTINGS", cpumeter: "CPU METER", memmeter: "MEM METER",
        audiometer: "AUDIO METER", barcode: "BARCODE", visualizer: "VISUALISER", media: "MEDIA", notifications: "NOTIFICATIONS",
        tray: "SYSTEM TRAY", layout: "HYPR LAYOUT", herdr: "HERDR AGENTS", expander: "EXPANDER"
    })
    readonly property var allModKeys: Object.keys(modNames).filter(k => k !== "expander")
    function modLabel(k) {
        if (k === "expander") return "EXPANDER"
        if (ShellState.isExpanderKey(k)) return "EXPANDER #" + k.split("_")[1]
        return modNames[k] || k.toUpperCase()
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
            for (const k of (b[sec] || [])) out.push({ key: k, section: sec, mk: barTab.ctx.barId + "." + sec + "." + k })
        }
        return out
    }
    readonly property var unusedMods: {
        const b = barTab.ctx.bar()
        return allModKeys.filter(k => ["left", "center", "right"].every(s => (b[s] || []).indexOf(k) < 0))
    }
    readonly property var visSample: {
        const out = []
        for (let i = 0; i < 32; i++) {
            const x = i / 31
            out.push(Math.min(1, 0.95 * Math.exp(-x * 5) + 0.45 * Math.exp(-((x - 0.42) * (x - 0.42)) / 0.01)
                               + 0.25 * Math.exp(-((x - 0.75) * (x - 0.75)) / 0.004) + 0.12 * Math.abs(Math.sin(i * 1.7))))
        }
        return out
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
        const oldK = barTab.ctx.barId + "." + fromSec + "." + k, newK = barTab.ctx.barId + "." + toSec + "." + k
        if (L.moduleOverrides && L.moduleOverrides[oldK]) {
            L.moduleOverrides[newK] = L.moduleOverrides[oldK]
            delete L.moduleOverrides[oldK]
        }
        ShellState.layout = L
        ShellState.scheduleSave("layout")
    }

    // ── 1. TOP BAR TOPOLOGY & EDGE ──
    CustomizerCard {
        title: "TOP BAR TOPOLOGY & EDGE"
        description: "Choose one continuous bar or separate islands. Use Frames → Viewport Bezel to change how the bar joins the bezel."
        badge: barTab.topMetrics.shape.toUpperCase() + " · " + ShellState.frameModeOf("top").toUpperCase()
        CustomizerLabel { text: "BAR SHAPE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "frameless", t: "RAW" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" }, { v: "notch", t: "NOTCH" }, { v: "full", t: "FULL" } ]
            current: barTab.topMetrics.shape
            onChose: v => {
                if (v === "notch" && !(barTab.ctx.bar().notches || []).length)
                    barTab.ctx.setBar("notches", [{ edge: "bottom", pos: 0.5, width: 300, depth: 28, slope: 28, radius: 0 }])
                barTab.ctx.setBar("shape", v)
            }
        }
        CustomizerLabel { text: ShellState.barInFrame("top") ? "EDGE PLACEMENT: FLUSH (" + ShellState.frameModeOf("top").toUpperCase() + ")" : "EDGE PLACEMENT"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            enabled: !ShellState.barInFrame("top")
            options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
            current: barTab.topMetrics.attach
            onChose: v => barTab.ctx.setBar("attach", v)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "HEIGHT"; from: 22; to: 46; step: 1; unit: "px"; displayScale: 1; value: barTab.topMetrics.height; onMoved: v => barTab.ctx.setBar("height", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "OUTER GAP"; enabled: ShellState.frameModeOf("top") !== "fused"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1; value: barTab.ctx.bar().gapsOut !== undefined ? barTab.ctx.bar().gapsOut : 6; onMoved: v => barTab.ctx.setBar("gapsOut", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "SPLIT GAP"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1; value: barTab.ctx.bar().islandGap !== undefined ? barTab.ctx.bar().islandGap : 8; onMoved: v => barTab.ctx.setBar("islandGap", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            TacticalToggle {
                label: "TOP VISIBLE"; checked: barTab.ctx.bar().enabled !== false
                onToggled: on => {
                    const botOff = !barTab.bottomVisible
                    if (!on && botOff) barTab.ctx.risky("Both top & bottom bars disabled", () => barTab.ctx.setBar("enabled", false))
                    else barTab.ctx.setBar("enabled", on)
                }
            }
            TacticalToggle {
                label: "RESERVE EDGE"; enabled: !ShellState.barInFrame("top"); checked: barTab.ctx.bar().exclusiveZone !== false
                onToggled: on => on ? barTab.ctx.setBar("exclusiveZone", true) : barTab.ctx.risky("Exclusive zone disabled", () => barTab.ctx.setBar("exclusiveZone", false))
            }
        }
    }

    // ── 2. BOTTOM BAR (DUAL-EDGE) ──
    CustomizerCard {
        title: "BOTTOM BAR (DUAL-EDGE)"
        description: "Ruler shows a thin calibration strip. Islands separate groups, Dock fills the edge, and Notch adds a bay."
        badge: barTab.bottomVisible ? barTab.bottomConfig.mode.toUpperCase() : "OFF"
        CustomizerPicker {
            options: [ { v: "off", t: "OFF" }, { v: "ruler", t: "RULER" }, { v: "islands", t: "ISLANDS" }, { v: "dock", t: "DOCK" }, { v: "notched", t: "NOTCH" } ]
            current: barTab.bottomVisible ? barTab.bottomConfig.mode : "off"
            onChose: v => barTab.setBottomMode(v)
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
            CustomizerSlider { Layout.fillWidth: true; label: "HEIGHT"; from: barTab.bottomConfig.mode === "dock" ? 26 : 18; to: barTab.bottomConfig.mode === "ruler" ? 28 : 46; step: 1; unit: "px"; displayScale: 1
                               value: barTab.bottomMetrics.height; onMoved: v => ShellState.set("layout", "bars.bottom.height", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "OUTER GAP"; enabled: barTab.bottomConfig.mode !== "ruler" && ShellState.frameModeOf("bottom") !== "fused"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ShellState.bar("bottom").gapsOut !== undefined ? Number(ShellState.bar("bottom").gapsOut) : 6; onMoved: v => ShellState.set("layout", "bars.bottom.gapsOut", v) }
        }
    }

    ClockCard      {}
    BarMotionCard  { tab: barTab }
    ModuleListCard { tab: barTab }
    DecalsFxCard   { tab: barTab }
}
