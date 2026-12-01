pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry

ColumnLayout {
    id: root
    required property var tab
    Layout.fillWidth: true
    spacing: 16
    function selectBar(id) {
        if (tab.motionBarId === id) return
        Ui.previewBarReveal = false
        Ui.previewNotch = false
        tab.motionBarId = id
    }

    CustomizerCard {
        id: revCard
        title: "Auto-hide"
        advanced: true
        description: "Choose what stays visible, then set what reveals the other sections. Linger is how long they stay open after you leave."
        badge: ((root.tab.motionBar().reveal || {}).mode || "all").toUpperCase()
        open: false
        readonly property var rev: root.tab.motionBar().reveal || ({})
        readonly property var revEvents: Array.isArray(rev.peekOnEvents) ? rev.peekOnEvents : []
        readonly property var barModKeys: {
            const b = root.tab.motionBar(), out = []
            for (const s of ["left", "center", "right"]) for (const k of (b[s] || [])) if (out.indexOf(k) < 0) out.push(k)
            return out
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: root.tab.motionBarId === "top"; onPicked: root.selectBar("top") }
            CustomizerChoice { text: "BOT BAR"; active: root.tab.motionBarId === "bottom"; onPicked: root.selectBar("bottom") }
            CustomizerChoice { text: Ui.previewBarReveal ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewBarReveal; enabled: (revCard.rev.mode || "all") !== "all"; onPicked: { Ui.previewRevealBarId = root.tab.motionBarId; Ui.previewBarReveal = !Ui.previewBarReveal } }
        }
        CustomizerLabel { text: "VISIBLE AT REST"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            options: [ { v: "all", t: "ALL" }, { v: "center", t: "CENTER" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" },
                       { v: "center-left", t: "C+L" }, { v: "center-right", t: "C+R" }, { v: "edges", t: "EDGES" } ]
            current: revCard.rev.mode || "all"
            onChose: v => root.tab.setMotionBar("reveal", "mode", v)
        }
        CustomizerLabel { visible: (revCard.rev.mode || "all") !== "all"; text: "REVEAL TRIGGER & SLIDE ORIGIN"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            visible: (revCard.rev.mode || "all") !== "all"
            options: [ { v: "pinned", t: "HOVER PINNED" }, { v: "module", t: "HOVER MODULE" }, { v: "edge", t: "SCREEN EDGE" } ]
            current: revCard.rev.trigger || "pinned"
            onChose: v => root.tab.setMotionBar("reveal", "trigger", v)
        }
        Flow {
            visible: (revCard.rev.mode || "all") !== "all" && (revCard.rev.trigger || "pinned") === "module"
            Layout.fillWidth: true; spacing: 3
            Repeater {
                model: revCard.barModKeys
                CustomizerChoice {
                    required property string modelData
                    Layout.fillWidth: false; implicitWidth: Math.max(46, text.length * 6 + 12); implicitHeight: 17
                    text: root.tab.modLabel(modelData)
                    active: (root.tab.motionBar().reveal || {}).triggerModule === modelData
                    onPicked: root.tab.setMotionBar("reveal", "triggerModule", modelData)
                }
            }
        }
        CustomizerPicker {
            visible: (revCard.rev.mode || "all") !== "all"
            options: [ { v: "center", t: "FROM CENTER" }, { v: "edge", t: "FROM SIDES" }, { v: "slide-y", t: "TOP / BOT" } ]
            current: revCard.rev.origin || "center"
            onChose: v => root.tab.setMotionBar("reveal", "origin", v)
        }
        CustomizerCard {
            title: "Advanced timing"
            open: false
            visible: (revCard.rev.mode || "all") !== "all"
            ColumnLayout {
                visible: (revCard.rev.mode || "all") !== "all"
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                   value: revCard.rev.openDelayMs !== undefined ? Number(revCard.rev.openDelayMs) : 60
                                   onMoved: v => root.tab.setMotionBar("reveal", "openDelayMs", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                   value: revCard.rev.closeDelayMs !== undefined ? Number(revCard.rev.closeDelayMs) : 650
                                   onMoved: v => root.tab.setMotionBar("reveal", "closeDelayMs", v) }
            }
        }
        RowLayout {
            visible: (revCard.rev.mode || "all") !== "all"
            Layout.fillWidth: true; spacing: 4
            TacticalToggle { settingsRow: true; label: "Mid-click pin"; checked: revCard.rev.clickPin !== false
                             onToggled: on => root.tab.setMotionBar("reveal", "clickPin", on) }
            Repeater {
                model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                CustomizerChoice {
                    required property var modelData
                    text: modelData.t; implicitHeight: 17
                    active: revCard.revEvents.indexOf(modelData.v) >= 0
                    onPicked: root.tab.toggleMotionEvent("reveal", modelData.v)
                }
            }
        }
    }

    CustomizerCard {
        id: nmCard
        title: "Notch motion"
        advanced: true
        description: "Choose a notch shape or attachment first. Depth and width control how far a bay expands; peek events open it temporarily."
        badge: ((root.tab.motionBar().notchMotion || {}).behavior || "static").toUpperCase()
        open: false
        readonly property var nm: root.tab.motionBar().notchMotion || ({})
        readonly property var nmEvents: Array.isArray(nm.peekOnEvents) ? nm.peekOnEvents : []
        readonly property var nmMods: Array.isArray(nm.modules) ? nm.modules : []
        readonly property string edgeMode: ShellState.frameModeOf(root.tab.motionBarId)
        readonly property var bar: root.tab.motionBar()
        readonly property var metrics: BarGeometry.metrics(bar, root.tab.motionBarId === "bottom", {}, ShellState.barInFrame(root.tab.motionBarId))
        readonly property bool canMorph: metrics.active && !metrics.ruler && edgeMode !== "tabs"
            && (metrics.shape === "notch" || metrics.attach === "center-flush"
                || ["left", "center", "right"].some(section => (bar[section] || []).some(key =>
                    (ShellState.layout.moduleOverrides?.[root.tab.motionBarId + "." + section + "." + key] || {}).attach === "notch")))

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: root.tab.motionBarId === "top"; onPicked: root.selectBar("top") }
            CustomizerChoice { text: "BOT BAR"; active: root.tab.motionBarId === "bottom"; onPicked: root.selectBar("bottom") }
            CustomizerChoice { text: Ui.previewNotch ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewNotch; enabled: nmCard.canMorph && (nmCard.nm.behavior || "static") !== "static"; onPicked: { Ui.previewNotchBarId = root.tab.motionBarId; Ui.previewNotch = !Ui.previewNotch } }
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: nmCard.canMorph ? "Notch behavior" : nmCard.edgeMode === "tabs"
                ? "Tabs extend through bezel settings in the module inspector. Choose Floating or Fused for notch morphing."
                : "Enable the bar and choose a Notch shape or Center Notch edge placement to preview this motion."
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerPicker {
            options: [ { v: "static", t: "STATIC" }, { v: "fold-in", t: "FOLD-IN" }, { v: "extend", t: "EXTEND" }, { v: "fold-away", t: "FOLD-AWAY" } ]
            current: nmCard.nm.behavior || "static"
            onChose: v => root.tab.setMotionBar("notchMotion", "behavior", v)
        }
        CustomizerPicker {
            visible: (nmCard.nm.behavior || "static") !== "static"
            options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT ONLY" } ]
            current: nmCard.nm.trigger || "hover+click"
            onChose: v => root.tab.setMotionBar("notchMotion", "trigger", v)
        }
        CustomizerCard {
            title: "Advanced size and timing"
            open: false
            visible: (nmCard.nm.behavior || "static") !== "static"
            RowLayout {
                visible: (nmCard.nm.behavior || "static") !== "static"
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Extended depth"; from: 8; to: 48; step: 2; unit: "px"; displayScale: 1
                                   value: nmCard.nm.extendDepth !== undefined ? Number(nmCard.nm.extendDepth) : 22
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "extendDepth", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Extended width"; from: 0; to: 260; step: 10; unit: "px"; displayScale: 1
                                   value: nmCard.nm.extendWidth !== undefined ? Number(nmCard.nm.extendWidth) : 140
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "extendWidth", v) }
            }
            RowLayout {
                visible: (nmCard.nm.behavior || "static") !== "static"
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 600; step: 20; unit: "ms"; displayScale: 1
                                   value: nmCard.nm.openDelayMs !== undefined ? Number(nmCard.nm.openDelayMs) : 60
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "openDelayMs", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                   value: nmCard.nm.closeDelayMs !== undefined ? Number(nmCard.nm.closeDelayMs) : 650
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "closeDelayMs", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Event hold time"; from: 1000; to: 8000; step: 200; unit: "ms"; displayScale: 1
                                   value: nmCard.nm.peekHoldMs !== undefined ? Number(nmCard.nm.peekHoldMs) : 3000
                                   onMoved: v => root.tab.setMotionBar("notchMotion", "peekHoldMs", v) }
            }
        }
        RowLayout {
            visible: (nmCard.nm.behavior || "static") !== "static"
            Layout.fillWidth: true; spacing: 3
            CustomizerLabel { text: "EVENTS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            Repeater {
                model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                CustomizerChoice {
                    required property var modelData
                    text: modelData.t; implicitHeight: 17
                    active: nmCard.nmEvents.indexOf(modelData.v) >= 0
                    onPicked: root.tab.toggleMotionEvent("notchMotion", modelData.v)
                }
            }
        }
        CustomizerLabel { text: "NOTCH BAY MODULES (CLICK TO MOVE IN/OUT)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        Flow {
            Layout.fillWidth: true; spacing: 3
            Repeater {
                model: root.tab.allModKeys
                CustomizerChoice {
                    required property string modelData
                    Layout.fillWidth: false; implicitWidth: Math.max(48, text.length * 6 + 12); implicitHeight: 17
                    text: root.tab.modLabel(modelData)
                    active: nmCard.nmMods.indexOf(modelData) >= 0
                    onPicked: ShellState.toggleNotchModule(root.tab.motionBarId, modelData, true)
                }
            }
        }
    }
}
