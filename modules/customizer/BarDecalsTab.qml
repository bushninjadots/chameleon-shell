pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: tab
    required property var ctx
    Layout.fillWidth: true
    spacing: 7

    property string expandedModKey: ""
    property string motionBarId: "top"

    readonly property var modNames: ({
        workspaces: "WORKSPACES", clock: "CLOCK", net: "NET", volume: "VOLUME", sysstatus: "SYS.STATUS",
        cpumem: "CPU / MEM", settings: "SETTINGS", cpumeter: "CPU METER", memmeter: "MEM METER",
        audiometer: "AUDIO METER", barcode: "BARCODE", visualizer: "VISUALISER", notifications: "NOTIFICATIONS",
        tray: "SYSTEM TRAY", layout: "HYPR LAYOUT", expander: "EXPANDER"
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
    readonly property var activeMods: {
        const b = tab.ctx.bar()
        const out = []
        for (const sec of ["left", "center", "right"]) {
            for (const k of (b[sec] || [])) out.push({ key: k, section: sec, mk: tab.ctx.barId + "." + sec + "." + k })
        }
        return out
    }
    readonly property var unusedMods: {
        const b = tab.ctx.bar()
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
        const arr = (tab.ctx.bar()[target] || []).slice()
        if (arr.indexOf(k) < 0) { arr.push(k); tab.ctx.setBar(target, arr) }
    }
    function removeMod(k, sec) {
        const arr = (tab.ctx.bar()[sec] || []).filter(x => x !== k)
        tab.ctx.setBar(sec, arr)
    }
    function moveModSection(k, fromSec, toSec) {
        if (fromSec === toSec) return
        const L = ShellState.clone(ShellState.layout)
        const b = L.bars[tab.ctx.barId]
        b[fromSec] = (b[fromSec] || []).filter(x => x !== k)
        const dst = (b[toSec] || []).slice(); dst.push(k); b[toSec] = dst
        const oldK = tab.ctx.barId + "." + fromSec + "." + k, newK = tab.ctx.barId + "." + toSec + "." + k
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
        badge: (tab.ctx.bar().shape || "islands").toUpperCase()
        CustomizerLabel { text: "FRAME MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "frameless", t: "RAW" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" }, { v: "notch", t: "NOTCH" }, { v: "full", t: "FULL" } ]
            current: tab.ctx.bar().shape
            onChose: v => {
                if (v === "notch" && !(tab.ctx.bar().notches || []).length)
                    tab.ctx.setBar("notches", [{ edge: "bottom", pos: 0.5, width: 300, depth: 28, slope: 28, radius: 0 }])
                tab.ctx.setBar("shape", v)
            }
        }
        CustomizerLabel { text: "EDGE ATTACHMENT"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
            current: tab.ctx.bar().attach || (tab.ctx.bar().shape === "full" ? "flush" : "floating")
            onChose: v => tab.ctx.setBar("attach", v)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "HEIGHT"; from: 22; to: 46; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.bar().height || 30; onMoved: v => tab.ctx.setBar("height", v) }
            ParametricSlider { Layout.fillWidth: true; label: "OUTER GAP"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.bar().gapsOut !== undefined ? tab.ctx.bar().gapsOut : 6; onMoved: v => tab.ctx.setBar("gapsOut", v) }
            ParametricSlider { Layout.fillWidth: true; label: "SPLIT GAP"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.bar().islandGap !== undefined ? tab.ctx.bar().islandGap : 8; onMoved: v => tab.ctx.setBar("islandGap", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 10
            TacticalToggle {
                label: "TOP VISIBLE"; checked: tab.ctx.bar().enabled !== false
                onToggled: on => {
                    const botOff = (ShellState.bar("bottom").mode || "off") === "off"
                    if (!on && botOff) tab.ctx.risky("Both top & bottom bars disabled", () => tab.ctx.setBar("enabled", false))
                    else tab.ctx.setBar("enabled", on)
                }
            }
            TacticalToggle {
                label: "EXCLUSIVE"; checked: tab.ctx.bar().exclusiveZone !== false
                onToggled: on => on ? tab.ctx.setBar("exclusiveZone", true) : tab.ctx.risky("Exclusive zone disabled", () => tab.ctx.setBar("exclusiveZone", false))
            }
        }
    }

    // ── 2. BOTTOM BAR (DUAL-EDGE) ──
    CustomizerCard {
        title: "BOTTOM BAR (DUAL-EDGE)"
        badge: (ShellState.bar("bottom").mode || "off").toUpperCase()
        CustomizerPicker {
            options: [ { v: "off", t: "OFF" }, { v: "ruler", t: "RULER" }, { v: "islands", t: "ISLANDS" }, { v: "dock", t: "DOCK" }, { v: "notched", t: "NOTCH" } ]
            current: ShellState.bar("bottom").mode || "off"
            onChose: v => {
                if (v === "off" && tab.ctx.bar().enabled === false)
                    tab.ctx.risky("Both top & bottom bars disabled", () => ShellState.set("layout", "bars.bottom.mode", "off"))
                else ShellState.set("layout", "bars.bottom.mode", v)
            }
        }
        CustomizerPicker {
            visible: (ShellState.bar("bottom").mode || "off") !== "off" && (ShellState.bar("bottom").mode || "off") !== "ruler"
            options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
            current: ShellState.bar("bottom").attach || "flush"
            onChose: v => ShellState.set("layout", "bars.bottom.attach", v)
        }
        RowLayout {
            visible: (ShellState.bar("bottom").mode || "off") !== "off"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "HEIGHT"; from: 18; to: 46; step: 1; unit: "px"; displayScale: 1
                               value: Number(ShellState.bar("bottom").height) || 22; onMoved: v => ShellState.set("layout", "bars.bottom.height", v) }
            ParametricSlider { Layout.fillWidth: true; label: "OUTER GAP"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ShellState.bar("bottom").gapsOut !== undefined ? Number(ShellState.bar("bottom").gapsOut) : 6; onMoved: v => ShellState.set("layout", "bars.bottom.gapsOut", v) }
        }
    }

    BarMotionCard  { tab: tab }
    ModuleListCard { tab: tab }
    DecalsFxCard   { tab: tab }
}
