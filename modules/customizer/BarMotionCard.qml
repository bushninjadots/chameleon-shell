pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: root
    required property var tab
    Layout.fillWidth: true
    spacing: 7

    CustomizerCard {
        id: revCard
        title: "BAR HOVER-REVEAL"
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
            CustomizerChoice { text: "TOP BAR"; active: root.tab.motionBarId === "top"; onPicked: root.tab.motionBarId = "top" }
            CustomizerChoice { text: "BOT BAR"; active: root.tab.motionBarId === "bottom"; onPicked: root.tab.motionBarId = "bottom" }
            CustomizerChoice { text: Ui.previewBarReveal ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewBarReveal; onPicked: Ui.previewBarReveal = !Ui.previewBarReveal }
        }
        CustomizerLabel { text: "VISIBLE AT REST"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "all", t: "ALL" }, { v: "center", t: "CENTER" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" },
                       { v: "center-left", t: "C+L" }, { v: "center-right", t: "C+R" }, { v: "edges", t: "EDGES" } ]
            current: revCard.rev.mode || "all"
            onChose: v => root.tab.setMotionBar("reveal", "mode", v)
        }
        CustomizerLabel { visible: (revCard.rev.mode || "all") !== "all"; text: "REVEAL TRIGGER & SLIDE ORIGIN"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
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
        RowLayout {
            visible: (revCard.rev.mode || "all") !== "all"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "OPEN DELAY"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                               value: revCard.rev.openDelayMs !== undefined ? Number(revCard.rev.openDelayMs) : 60
                               onMoved: v => root.tab.setMotionBar("reveal", "openDelayMs", v) }
            ParametricSlider { Layout.fillWidth: true; label: "LINGER"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                               value: revCard.rev.closeDelayMs !== undefined ? Number(revCard.rev.closeDelayMs) : 650
                               onMoved: v => root.tab.setMotionBar("reveal", "closeDelayMs", v) }
        }
        RowLayout {
            visible: (revCard.rev.mode || "all") !== "all"
            Layout.fillWidth: true; spacing: 4
            TacticalToggle { label: "MID-CLICK PIN"; checked: revCard.rev.clickPin !== false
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
        title: "NOTCH MORPH & FOLD"
        badge: ((root.tab.motionBar().notchMotion || {}).behavior || "static").toUpperCase()
        open: false
        readonly property var nm: root.tab.motionBar().notchMotion || ({})
        readonly property var nmEvents: Array.isArray(nm.peekOnEvents) ? nm.peekOnEvents : []
        readonly property var nmMods: Array.isArray(nm.modules) ? nm.modules : []

        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "TOP BAR"; active: root.tab.motionBarId === "top"; onPicked: root.tab.motionBarId = "top" }
            CustomizerChoice { text: "BOT BAR"; active: root.tab.motionBarId === "bottom"; onPicked: root.tab.motionBarId = "bottom" }
            CustomizerChoice { text: Ui.previewNotch ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewNotch; onPicked: Ui.previewNotch = !Ui.previewNotch }
        }
        CustomizerLabel { text: "NOTCH BEHAVIOR (WORKS WITH NOTCH & CENTER-NOTCH)"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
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
        RowLayout {
            visible: (nmCard.nm.behavior || "static") !== "static"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "EXT DEPTH"; from: 8; to: 48; step: 2; unit: "px"; displayScale: 1
                               value: nmCard.nm.extendDepth !== undefined ? Number(nmCard.nm.extendDepth) : 22
                               onMoved: v => root.tab.setMotionBar("notchMotion", "extendDepth", v) }
            ParametricSlider { Layout.fillWidth: true; label: "EXT WIDTH"; from: 0; to: 260; step: 10; unit: "px"; displayScale: 1
                               value: nmCard.nm.extendWidth !== undefined ? Number(nmCard.nm.extendWidth) : 140
                               onMoved: v => root.tab.setMotionBar("notchMotion", "extendWidth", v) }
        }
        RowLayout {
            visible: (nmCard.nm.behavior || "static") !== "static"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "OPEN"; from: 0; to: 600; step: 20; unit: "ms"; displayScale: 1
                               value: nmCard.nm.openDelayMs !== undefined ? Number(nmCard.nm.openDelayMs) : 60
                               onMoved: v => root.tab.setMotionBar("notchMotion", "openDelayMs", v) }
            ParametricSlider { Layout.fillWidth: true; label: "LINGER"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                               value: nmCard.nm.closeDelayMs !== undefined ? Number(nmCard.nm.closeDelayMs) : 650
                               onMoved: v => root.tab.setMotionBar("notchMotion", "closeDelayMs", v) }
            ParametricSlider { Layout.fillWidth: true; label: "HOLD"; from: 1000; to: 8000; step: 200; unit: "ms"; displayScale: 1
                               value: nmCard.nm.peekHoldMs !== undefined ? Number(nmCard.nm.peekHoldMs) : 3000
                               onMoved: v => root.tab.setMotionBar("notchMotion", "peekHoldMs", v) }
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
                    onPicked: root.tab.toggleMotionEvent("notchMotion", modelData.v)
                }
            }
        }
        CustomizerLabel { text: "NOTCH BAY MODULES (CLICK TO MOVE IN/OUT)"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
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
