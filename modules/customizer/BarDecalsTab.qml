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

    // ── 2b. BAR HOVER-REVEAL ("BAR PEEK") ──
    CustomizerCard {
        id: revCard
        title: "BAR HOVER-REVEAL"
        badge: ((tab.motionBar().reveal || {}).mode || "all").toUpperCase()
        open: false
        readonly property var rev: tab.motionBar().reveal || ({})
        readonly property var revEvents: Array.isArray(rev.peekOnEvents) ? rev.peekOnEvents : []
        readonly property var barModKeys: {
            const b = tab.motionBar(), out = []
            for (const s of ["left", "center", "right"]) for (const k of (b[s] || [])) if (out.indexOf(k) < 0) out.push(k)
            return out
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: tab.motionBarId === "top"; onPicked: tab.motionBarId = "top" }
            CustomizerChoice { text: "BOT BAR"; active: tab.motionBarId === "bottom"; onPicked: tab.motionBarId = "bottom" }
            CustomizerChoice { text: Ui.previewBarReveal ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewBarReveal; onPicked: Ui.previewBarReveal = !Ui.previewBarReveal }
        }
        CustomizerLabel { text: "VISIBLE AT REST"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "all", t: "ALL" }, { v: "center", t: "CENTER" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" },
                       { v: "center-left", t: "C+L" }, { v: "center-right", t: "C+R" }, { v: "edges", t: "EDGES" } ]
            current: revCard.rev.mode || "all"
            onChose: v => tab.setMotionBar("reveal", "mode", v)
        }
        CustomizerLabel { visible: (revCard.rev.mode || "all") !== "all"; text: "REVEAL TRIGGER & SLIDE ORIGIN"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: (revCard.rev.mode || "all") !== "all"
            options: [ { v: "pinned", t: "HOVER PINNED" }, { v: "module", t: "HOVER MODULE" }, { v: "edge", t: "SCREEN EDGE" } ]
            current: revCard.rev.trigger || "pinned"
            onChose: v => tab.setMotionBar("reveal", "trigger", v)
        }
        Flow {
            visible: (revCard.rev.mode || "all") !== "all" && (revCard.rev.trigger || "pinned") === "module"
            Layout.fillWidth: true; spacing: 3
            Repeater {
                model: revCard.barModKeys
                CustomizerChoice {
                    required property string modelData
                    Layout.fillWidth: false; implicitWidth: Math.max(46, text.length * 6 + 12); implicitHeight: 17
                    text: tab.modLabel(modelData)
                    active: (tab.motionBar().reveal || {}).triggerModule === modelData
                    onPicked: tab.setMotionBar("reveal", "triggerModule", modelData)
                }
            }
        }
        CustomizerPicker {
            visible: (revCard.rev.mode || "all") !== "all"
            options: [ { v: "center", t: "FROM CENTER" }, { v: "edge", t: "FROM SIDES" }, { v: "slide-y", t: "TOP / BOT" } ]
            current: revCard.rev.origin || "center"
            onChose: v => tab.setMotionBar("reveal", "origin", v)
        }
        RowLayout {
            visible: (revCard.rev.mode || "all") !== "all"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "OPEN DELAY"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                               value: revCard.rev.openDelayMs !== undefined ? Number(revCard.rev.openDelayMs) : 60
                               onMoved: v => tab.setMotionBar("reveal", "openDelayMs", v) }
            ParametricSlider { Layout.fillWidth: true; label: "LINGER"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                               value: revCard.rev.closeDelayMs !== undefined ? Number(revCard.rev.closeDelayMs) : 650
                               onMoved: v => tab.setMotionBar("reveal", "closeDelayMs", v) }
        }
        RowLayout {
            visible: (revCard.rev.mode || "all") !== "all"
            Layout.fillWidth: true; spacing: 4
            TacticalToggle { label: "MID-CLICK PIN"; checked: revCard.rev.clickPin !== false
                             onToggled: on => tab.setMotionBar("reveal", "clickPin", on) }
            Repeater {
                model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                CustomizerChoice {
                    required property var modelData
                    text: modelData.t; implicitHeight: 17
                    active: revCard.revEvents.indexOf(modelData.v) >= 0
                    onPicked: tab.toggleMotionEvent("reveal", modelData.v)
                }
            }
        }
    }

    // ── 2c. NOTCH MORPH / FOLD ──
    CustomizerCard {
        id: nmCard
        title: "NOTCH MORPH & FOLD"
        badge: ((tab.motionBar().notchMotion || {}).behavior || "static").toUpperCase()
        open: false
        readonly property var nm: tab.motionBar().notchMotion || ({})
        readonly property var nmEvents: Array.isArray(nm.peekOnEvents) ? nm.peekOnEvents : []
        readonly property var nmMods: Array.isArray(nm.modules) ? nm.modules : []

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: tab.motionBarId === "top"; onPicked: tab.motionBarId = "top" }
            CustomizerChoice { text: "BOT BAR"; active: tab.motionBarId === "bottom"; onPicked: tab.motionBarId = "bottom" }
            CustomizerChoice { text: Ui.previewNotch ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewNotch; onPicked: Ui.previewNotch = !Ui.previewNotch }
        }
        CustomizerLabel { text: "NOTCH BEHAVIOR (WORKS WITH NOTCH & CENTER-NOTCH)"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "static", t: "STATIC" }, { v: "fold-in", t: "FOLD-IN" }, { v: "extend", t: "EXTEND" }, { v: "fold-away", t: "FOLD-AWAY" } ]
            current: nmCard.nm.behavior || "static"
            onChose: v => tab.setMotionBar("notchMotion", "behavior", v)
        }
        CustomizerPicker {
            visible: (nmCard.nm.behavior || "static") !== "static"
            options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT ONLY" } ]
            current: nmCard.nm.trigger || "hover+click"
            onChose: v => tab.setMotionBar("notchMotion", "trigger", v)
        }
        RowLayout {
            visible: (nmCard.nm.behavior || "static") !== "static"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "EXT DEPTH"; from: 8; to: 48; step: 2; unit: "px"; displayScale: 1
                               value: nmCard.nm.extendDepth !== undefined ? Number(nmCard.nm.extendDepth) : 22
                               onMoved: v => tab.setMotionBar("notchMotion", "extendDepth", v) }
            ParametricSlider { Layout.fillWidth: true; label: "EXT WIDTH"; from: 0; to: 260; step: 10; unit: "px"; displayScale: 1
                               value: nmCard.nm.extendWidth !== undefined ? Number(nmCard.nm.extendWidth) : 140
                               onMoved: v => tab.setMotionBar("notchMotion", "extendWidth", v) }
        }
        RowLayout {
            visible: (nmCard.nm.behavior || "static") !== "static"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "OPEN"; from: 0; to: 600; step: 20; unit: "ms"; displayScale: 1
                               value: nmCard.nm.openDelayMs !== undefined ? Number(nmCard.nm.openDelayMs) : 60
                               onMoved: v => tab.setMotionBar("notchMotion", "openDelayMs", v) }
            ParametricSlider { Layout.fillWidth: true; label: "LINGER"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                               value: nmCard.nm.closeDelayMs !== undefined ? Number(nmCard.nm.closeDelayMs) : 650
                               onMoved: v => tab.setMotionBar("notchMotion", "closeDelayMs", v) }
            ParametricSlider { Layout.fillWidth: true; label: "HOLD"; from: 1000; to: 8000; step: 200; unit: "ms"; displayScale: 1
                               value: nmCard.nm.peekHoldMs !== undefined ? Number(nmCard.nm.peekHoldMs) : 3000
                               onMoved: v => tab.setMotionBar("notchMotion", "peekHoldMs", v) }
        }
        RowLayout {
            visible: (nmCard.nm.behavior || "static") !== "static"
            Layout.fillWidth: true; spacing: 3
            CustomizerLabel { text: "EVENTS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Repeater {
                model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                CustomizerChoice {
                    required property var modelData
                    text: modelData.t; implicitHeight: 17
                    active: nmCard.nmEvents.indexOf(modelData.v) >= 0
                    onPicked: tab.toggleMotionEvent("notchMotion", modelData.v)
                }
            }
        }
        CustomizerLabel { text: "NOTCH BAY MODULES (CLICK TO MOVE IN/OUT)"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        Flow {
            Layout.fillWidth: true; spacing: 3
            Repeater {
                model: tab.allModKeys
                CustomizerChoice {
                    required property string modelData
                    Layout.fillWidth: false; implicitWidth: Math.max(48, text.length * 6 + 12); implicitHeight: 17
                    text: tab.modLabel(modelData)
                    active: nmCard.nmMods.indexOf(modelData) >= 0
                    onPicked: ShellState.toggleNotchModule(tab.motionBarId, modelData, true)
                }
            }
        }
    }

    // ── 3. INDIVIDUAL MODULES & SPLIT ISLANDS ──
    CustomizerCard {
        title: "MODULES & SPLIT ISLANDS"
        badge: tab.activeMods.length + " ACTIVE"

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: ":: LIVE DRAG"; active: Ui.editMode; onPicked: Ui.editMode = !Ui.editMode }
            CustomizerChoice { text: "+ EXPANDER"; onPicked: { const res = ShellState.addExpander(tab.ctx.barId, "right"); if (res) tab.expandedModKey = res.moduleKey } }
            CustomizerChoice { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules(tab.ctx.barId, true) }
            CustomizerChoice { text: "MERGE ALL"; onPicked: ShellState.splitAllModules(tab.ctx.barId, false) }
        }

        Repeater {
            model: tab.activeMods
            ColumnLayout {
                id: mrow
                required property var modelData
                readonly property string mk: modelData.mk
                readonly property var ov: (ShellState.layout.moduleOverrides || {})[mk] || {}
                readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
                readonly property string curAttach: ov.attach || "inherit"
                readonly property bool hasOv: Object.keys(ov).length > 0
                readonly property bool expanded: tab.expandedModKey === mk
                Layout.fillWidth: true; spacing: 4

                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    Rectangle {
                        width: 15; height: 17; color: Theme.base; border.width: 1; border.color: Theme.hairline
                        CustomizerLabel { anchors.centerIn: parent; text: mrow.modelData.section.charAt(0).toUpperCase(); color: Theme.signal; font.pixelSize: Theme.sizeXs }
                    }
                    CustomizerLabel {
                        text: tab.modLabel(mrow.modelData.key) + (mrow.hasOv ? "*" : "")
                        color: mrow.isSplit ? Theme.text : Theme.textSecondary
                        font.pixelSize: Theme.sizeXs; Layout.fillWidth: true; elide: Text.ElideRight
                    }
                    CustomizerChoice {
                        text: "SPLIT"; active: mrow.isSplit; Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 17
                        onPicked: mrow.isSplit ? ShellState.setModuleMany(mrow.mk, { split: undefined, attach: undefined }) : ShellState.setModuleMany(mrow.mk, { split: true })
                    }
                    CustomizerChoice { text: "FLT"; active: mrow.curAttach === "floating"; Layout.fillWidth: false; implicitWidth: 28; implicitHeight: 17; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating" }) }
                    CustomizerChoice { text: "FLS"; active: mrow.curAttach === "flush"; Layout.fillWidth: false; implicitWidth: 28; implicitHeight: 17; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "flush" }) }
                    CustomizerChoice { text: "NTC"; active: mrow.curAttach === "notch"; Layout.fillWidth: false; implicitWidth: 28; implicitHeight: 17; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "notch" }) }
                    CustomizerChoice { text: mrow.expanded ? "▴" : "✎"; active: mrow.expanded; Layout.fillWidth: false; implicitWidth: 22; implicitHeight: 17; onPicked: tab.expandedModKey = mrow.expanded ? "" : mrow.mk }
                }

                Rectangle {
                    visible: mrow.expanded
                    Layout.fillWidth: true
                    implicitHeight: mEditCol.implicitHeight + 12
                    color: Theme.base; border.width: 1; border.color: Theme.signal
                    ColumnLayout {
                        id: mEditCol; x: 7; y: 6; width: parent.width - 14; spacing: 5
                        // Expander-specific configuration when this module is an expander*
                        ColumnLayout {
                            id: expCol
                            visible: ShellState.isExpanderKey(mrow.modelData.key)
                            Layout.fillWidth: true; spacing: 4
                            readonly property var expMods: Array.isArray(mrow.ov.modules) ? mrow.ov.modules : []
                            readonly property var expEvents: Array.isArray(mrow.ov.peekOnEvents) ? mrow.ov.peekOnEvents : []
                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                CustomizerLabel { text: "EXPANDER // " + expCol.expMods.length + " MODS"; color: Theme.signal; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
                                CustomizerChoice {
                                    text: Ui.previewExpanderKey === mrow.mk ? "● PREVIEWING" : "PREVIEW OPEN"
                                    active: Ui.previewExpanderKey === mrow.mk
                                    Layout.fillWidth: false; implicitWidth: 88; implicitHeight: 17
                                    onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === mrow.mk ? "" : mrow.mk)
                                }
                            }
                            CustomizerPicker {
                                options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
                                current: mrow.ov.trigger || "hover+click"
                                onChose: v => ShellState.setModule(mrow.mk, "trigger", v)
                            }
                            CustomizerPicker {
                                options: [ { v: "left", t: "← LEFT" }, { v: "right", t: "RIGHT →" }, { v: "both", t: "↔ BOTH" }, { v: "shelf", t: "↕ SHELF" } ]
                                current: mrow.ov.direction || "left"
                                onChose: v => ShellState.setModule(mrow.mk, "direction", v)
                            }
                            CustomizerPicker {
                                options: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" }, { v: "custom", t: "TEXT" } ]
                                current: mrow.ov.glyph || "chevrons"
                                onChose: v => ShellState.setModule(mrow.mk, "glyph", v)
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                TacticalToggle { label: "COUNT"; checked: mrow.ov.showCount !== false; onToggled: on => ShellState.setModule(mrow.mk, "showCount", on) }
                                CustomizerChoice { text: "INHERIT"; active: (mrow.ov.panelStyle || "inherit") === "inherit"; onPicked: ShellState.setModule(mrow.mk, "panelStyle", "inherit") }
                                CustomizerChoice { text: "POCKET"; active: mrow.ov.panelStyle === "detached"; onPicked: ShellState.setModule(mrow.mk, "panelStyle", "detached") }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                ParametricSlider { Layout.fillWidth: true; label: "OPEN"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                                   value: mrow.ov.openDelayMs !== undefined ? Number(mrow.ov.openDelayMs) : 80
                                                   onMoved: v => ShellState.setModule(mrow.mk, "openDelayMs", v) }
                                ParametricSlider { Layout.fillWidth: true; label: "LINGER"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                                   value: mrow.ov.closeDelayMs !== undefined ? Number(mrow.ov.closeDelayMs) : 550
                                                   onMoved: v => ShellState.setModule(mrow.mk, "closeDelayMs", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 3
                                CustomizerLabel { text: "EVENTS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                Repeater {
                                    model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                                    CustomizerChoice {
                                        required property var modelData
                                        text: modelData.t; implicitHeight: 17
                                        active: expCol.expEvents.indexOf(modelData.v) >= 0
                                        onPicked: tab.toggleExpEvent(mrow.mk, mrow.ov, modelData.v)
                                    }
                                }
                            }
                            CustomizerLabel { text: "MODULES INSIDE EXPANDER (CLICK TO TOGGLE)"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            Flow {
                                Layout.fillWidth: true; spacing: 3
                                Repeater {
                                    model: tab.allModKeys
                                    CustomizerChoice {
                                        required property string modelData
                                        Layout.fillWidth: false; implicitWidth: Math.max(48, text.length * 6 + 12); implicitHeight: 17
                                        text: tab.modLabel(modelData)
                                        active: expCol.expMods.indexOf(modelData) >= 0
                                        onPicked: ShellState.toggleExpanderModule(tab.ctx.barId, mrow.mk, modelData, true)
                                    }
                                }
                            }
                            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 3
                            CustomizerChoice { text: "GLASS"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "glass", border: "hairline", cornerRadius: 999, chamferSize: 0 }) }
                            CustomizerChoice { text: "NOTCH"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "notch", fill: "solid", border: "accent", cornerRadius: 0, chamferSize: 12 }) }
                            CustomizerChoice { text: "COCKPIT"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "solid", border: "double-bevel", cornerRadius: 0, chamferSize: 10 }) }
                            CustomizerChoice { text: "BRACK"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "none", border: "brackets", cornerRadius: 0, chamferSize: 4 }) }
                            CustomizerChoice { text: "RAW"; onPicked: ShellState.setModuleMany(mrow.mk, { split: true, attach: "floating", fill: "none", border: "none" }) }
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "AUTO" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CHAMF" }, { v: "square", t: "SQR" }, { v: "parallelogram", t: "SLANT" } ]
                            current: mrow.ov.shapeOverride || ""; onChose: v => ShellState.setModule(mrow.mk, "shapeOverride", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "AUTO" }, { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "tinted", t: "TINT" }, { v: "none", t: "NONE" } ]
                            current: mrow.ov.fill || ""; onChose: v => ShellState.setModule(mrow.mk, "fill", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "double-bevel", t: "BEVEL" }, { v: "brackets", t: "BRACK" }, { v: "stepped", t: "STEP" }, { v: "accent", t: "ACC" }, { v: "none", t: "NONE" } ]
                            current: mrow.ov.border || ""; onChose: v => ShellState.setModule(mrow.mk, "border", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "A:AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
                            current: mrow.ov.accent || ""; onChose: v => ShellState.setModule(mrow.mk, "accent", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "B:AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TXT" } ]
                            current: mrow.ov.borderColor || ""; onChose: v => ShellState.setModule(mrow.mk, "borderColor", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "T:AUTO" }, { v: "text", t: "TXT" }, { v: "muted", t: "MUTE" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" } ]
                            current: mrow.ov.textColor || ""; onChose: v => ShellState.setModule(mrow.mk, "textColor", v || undefined)
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            ParametricSlider { Layout.fillWidth: true; label: "RADIUS"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.ov.cornerRadius !== undefined ? Number(mrow.ov.cornerRadius) : (tab.ctx.g("cornerRadius") || 0)
                                               onMoved: v => ShellState.setModule(mrow.mk, "cornerRadius", v) }
                            ParametricSlider { Layout.fillWidth: true; label: "CHAMFER"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.ov.chamferSize !== undefined ? Number(mrow.ov.chamferSize) : (tab.ctx.g("chamferSize") || 0)
                                               onMoved: v => ShellState.setModule(mrow.mk, "chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            ParametricSlider { Layout.fillWidth: true; label: "OPACITY"; from: 0; to: 1
                                               value: mrow.ov.opacity !== undefined ? Number(mrow.ov.opacity) : (tab.ctx.g("opacity") || 0.92)
                                               onMoved: v => ShellState.setModule(mrow.mk, "opacity", v) }
                            ParametricSlider { Layout.fillWidth: true; label: "BORDER"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.ov.borderSize !== undefined ? Number(mrow.ov.borderSize) : (tab.ctx.g("borderSize") !== undefined ? tab.ctx.g("borderSize") : 1)
                                               onMoved: v => ShellState.setModule(mrow.mk, "borderSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            CustomizerChoice { text: "L"; active: mrow.modelData.section === "left"; onPicked: { tab.expandedModKey = tab.ctx.barId + ".left." + mrow.modelData.key; tab.moveModSection(mrow.modelData.key, mrow.modelData.section, "left") } }
                            CustomizerChoice { text: "C"; active: mrow.modelData.section === "center"; onPicked: { tab.expandedModKey = tab.ctx.barId + ".center." + mrow.modelData.key; tab.moveModSection(mrow.modelData.key, mrow.modelData.section, "center") } }
                            CustomizerChoice { text: "R"; active: mrow.modelData.section === "right"; onPicked: { tab.expandedModKey = tab.ctx.barId + ".right." + mrow.modelData.key; tab.moveModSection(mrow.modelData.key, mrow.modelData.section, "right") } }
                            CustomizerChoice { visible: mrow.hasOv; text: "↺ RESET"; onPicked: ShellState.clearModule(mrow.mk) }
                            CustomizerChoice { text: "STASH"; onPicked: { tab.expandedModKey = ""; tab.removeMod(mrow.modelData.key, mrow.modelData.section) } }
                        }
                    }
                }
            }
        }

        Rectangle { visible: tab.unusedMods.length > 0; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        Flow {
            visible: tab.unusedMods.length > 0; Layout.fillWidth: true; spacing: 4
            Repeater {
                model: tab.unusedMods
                Rectangle {
                    id: uChip; required property string modelData
                    width: uTxt.implicitWidth + 12; height: 18
                    color: um.containsMouse ? Theme.signal : Theme.base; border.width: 1; border.color: Theme.hairline
                    CustomizerLabel { id: uTxt; anchors.centerIn: parent; text: "+ " + (tab.modNames[uChip.modelData] || uChip.modelData.toUpperCase()); color: um.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                    MouseArea { id: um; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.addMod(uChip.modelData, "right") }
                }
            }
        }
    }

    // ── 4. SURFACE, FILL & BLUR ──
    CustomizerCard {
        title: "SURFACE, FILL & BLUR"
        badge: (tab.ctx.g("fill") || "solid").toUpperCase()
        open: false
        CustomizerPicker { options: [ { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "gradient", t: "GRADIENT" }, { v: "tinted", t: "TINTED" }, { v: "none", t: "NONE" } ]
                           current: tab.ctx.g("fill"); onChose: v => tab.ctx.setG("fill", v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "OPACITY"; from: 0; to: 1; value: tab.ctx.g("opacity") || 0.92
                               onMoved: v => v < 0.15 ? tab.ctx.risky("Panel opacity below 15%", () => tab.ctx.setG("opacity", v)) : tab.ctx.setG("opacity", v) }
            ParametricSlider { Layout.fillWidth: true; label: "BLUR"; to: 32; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.g("blur") || 0; onMoved: v => tab.ctx.setG("blur", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { label: "REAL BLUR"; checked: Hypr.blurEnabled; onToggled: on => Hypr.setBlur(on) }
            TacticalToggle { label: "DECALS"; checked: tab.ctx.g("decals") === true; onToggled: on => tab.ctx.setG("decals", on) }
        }
        CustomizerPicker { options: [ { v: "off", t: "HUD OFF" }, { v: "edges", t: "DECALS" }, { v: "max", t: "MAX HUD" } ]
                           current: tab.ctx.g("hud") === "max" ? "max" : tab.ctx.g("decals") === true ? "edges" : "off"
                           onChose: v => { tab.ctx.setG("decals", v !== "off"); tab.ctx.setG("hud", v === "max" ? "max" : "off") } }
        CustomizerPicker { options: [ { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
                           current: tab.ctx.g("density"); onChose: v => tab.ctx.setG("density", v) }
        ParametricSlider { Layout.fillWidth: true; label: "HAZARD INTENSITY"; value: tab.ctx.g("hazardIntensity") !== undefined ? tab.ctx.g("hazardIntensity") : 1; onMoved: v => tab.ctx.setG("hazardIntensity", v) }
    }

    // ── 5. EDITABLE DECALS & STAMPS ──
    CustomizerCard {
        title: "EDITABLE DECALS & STAMPS"
        badge: ((ShellState.decals || {}).stampStyle || "code128").toUpperCase()
        open: false
        GridLayout {
            Layout.fillWidth: true; columns: 4; rowSpacing: 3; columnSpacing: 3
            Repeater {
                model: [ { k: "showGrid", t: "GRID" }, { k: "showCrosshairs", t: "CROSS" }, { k: "showRuler", t: "RULER" }, { k: "showTopLeft", t: "TL" },
                         { k: "showTopRight", t: "TR" }, { k: "showBottomLeft", t: "BL" }, { k: "showBottomRight", t: "BR" } ]
                CustomizerChoice {
                    required property var modelData; text: modelData.t
                    active: (ShellState.decals || {})[modelData.k] !== false
                    onPicked: ShellState.set("decals", modelData.k, !active)
                }
            }
        }
        CustomizerPicker {
            options: [ { v: "code128", t: "BARCODE" }, { v: "datamatrix", t: "MATRIX" }, { v: "serial-tag", t: "SERIAL" }, { v: "reticle", t: "RETICLE" }, { v: "custom-text", t: "TEXT" } ]
            current: (ShellState.decals || {}).stampStyle || "code128"
            onChose: v => ShellState.set("decals", "stampStyle", v)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerLabel { text: "LABEL"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 20
                color: Theme.base; border.width: 1; border.color: stampInput.activeFocus ? Theme.signal : Theme.hairline
                TextInput {
                    id: stampInput; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
                    text: (ShellState.decals || {}).customLabel || ""
                    color: Theme.text; selectionColor: Theme.signal; clip: true
                    font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    onTextEdited: ShellState.set("decals", "customLabel", text)
                }
            }
        }
        ParametricSlider { Layout.fillWidth: true; label: "DECAL SCALE"; from: 0.7; to: 1.4; step: 0.05; unit: "x"; displayScale: 1
                           value: (ShellState.decals || {}).scale || 1.0; onMoved: v => ShellState.set("decals", "scale", v) }
    }

    // ── 6. AUDIO VISUALISER (8 STYLES) ──
    CustomizerCard {
        title: "AUDIO VISUALISER"
        badge: (tab.ctx.g("visStyle") || "strands").toUpperCase()
        open: false
        GridLayout {
            Layout.fillWidth: true; columns: 4; rowSpacing: 4; columnSpacing: 4
            Repeater {
                model: ["waves", "bars", "mirror", "strands", "led", "spikes", "dots", "scope"]
                Rectangle {
                    id: tile; required property string modelData
                    readonly property bool on: (tab.ctx.g("visStyle") || "strands") === modelData
                    Layout.fillWidth: true; implicitHeight: 40; color: Theme.base
                    border.width: 1; border.color: on ? Theme.signal : (tm.containsMouse ? Theme.textSecondary : Theme.hairline)
                    SpectrumVis { x: 4; y: 4; width: parent.width - 8; height: 20; style: tile.modelData; preview: true; wanted: false; levels: tab.visSample }
                    CustomizerLabel { x: 4; y: 27; text: tile.modelData.toUpperCase(); color: tile.on ? Theme.signal : Theme.muted; font.pixelSize: Theme.sizeXs }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.ctx.setG("visStyle", tile.modelData) }
                }
            }
        }
        CustomizerPicker { options: [ { v: "gradient", t: "GRADIENT" }, { v: "accent", t: "ACCENT" }, { v: "mono", t: "MONO" } ]
                           current: tab.ctx.g("visColour") || "gradient"; onChose: v => tab.ctx.setG("visColour", v) }
        RowLayout {
            Layout.fillWidth: true
            CustomizerLabel { text: "ON THE BAR"; Layout.fillWidth: true }
            TacticalToggle {
                label: ""
                checked: ["left", "center", "right"].some(sec => (tab.ctx.bar()[sec] || []).indexOf("visualizer") !== -1)
                onToggled: on => {
                    for (const sec of ["left", "center", "right"]) {
                        const arr = (tab.ctx.bar()[sec] || []).filter(k => k !== "visualizer")
                        if (on && sec === "center") arr.push("visualizer")
                        tab.ctx.setBar(sec, arr)
                    }
                }
            }
        }
    }
}
