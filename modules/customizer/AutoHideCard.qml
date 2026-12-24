pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// AutoHideCard — BAR › HIDE: what stays visible at rest and what reveals the rest (top or bottom bar).
CustomizerCard {
    id: revCard
    required property var tab
    Layout.fillWidth: true
    title: "Auto-hide"
    searchWords: "reveal hover pin delay"
    description: "Choose which part of the bar stays visible, then what brings back the rest."
    badge: ((revCard.tab.motionBar().reveal || {}).mode || "all").toUpperCase()
    open: true      // the only card in BAR › AUTO-HIDE: start open so the section never looks empty
    readonly property var rev: revCard.tab.motionBar().reveal || ({})
    readonly property var revEvents: Array.isArray(rev.peekOnEvents) ? rev.peekOnEvents : []
    readonly property var barModKeys: {
        const b = revCard.tab.motionBar(), out = []
        for (const s of ["left", "center", "right"]) for (const k of (b[s] || [])) if (out.indexOf(k) < 0) out.push(k)
        return out
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        CustomizerChoice { text: "TOP BAR"; active: revCard.tab.motionBarId === "top"; onPicked: revCard.tab.selectMotionBar("top") }
        CustomizerChoice { text: "BOTTOM BAR"; active: revCard.tab.motionBarId === "bottom"; onPicked: revCard.tab.selectMotionBar("bottom") }
        CustomizerChoice { text: Ui.previewBarReveal ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewBarReveal; enabled: (revCard.rev.mode || "all") !== "all"; onPicked: { Ui.previewRevealBarId = revCard.tab.motionBarId; Ui.previewBarReveal = !Ui.previewBarReveal } }
    }
    CustomizerFlowPicker {
        showLabel: true
        label: qsTr("Visible at rest")
        options: [ { v: "all", t: "ALL" }, { v: "center", t: "CENTER" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" },
                   { v: "center-left", t: "CENTER + LEFT" }, { v: "center-right", t: "CENTER + RIGHT" }, { v: "edges", t: "EDGES" } ]
        current: revCard.rev.mode || "all"
        onChose: v => revCard.tab.setMotionBar("reveal", "mode", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("What brings back the rest")
        visible: (revCard.rev.mode || "all") !== "all"
        options: [ { v: "pinned", t: "HOVER VISIBLE PART" }, { v: "module", t: "HOVER ONE MODULE" }, { v: "edge", t: "SCREEN EDGE" } ]
        current: revCard.rev.trigger || "pinned"
        onChose: v => revCard.tab.setMotionBar("reveal", "trigger", v)
    }
    Flow {
        visible: (revCard.rev.mode || "all") !== "all" && (revCard.rev.trigger || "pinned") === "module"
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: revCard.barModKeys
            CustomizerChoice {
                required property string modelData
                Layout.fillWidth: false; implicitWidth: Math.max(46, captionWidth + 14); implicitHeight: 24
                text: revCard.tab.modLabel(modelData)
                active: (revCard.tab.motionBar().reveal || {}).triggerModule === modelData
                onPicked: revCard.tab.setMotionBar("reveal", "triggerModule", modelData)
            }
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Slides in from")
        visible: (revCard.rev.mode || "all") !== "all"
        options: [ { v: "center", t: "CENTER" }, { v: "edge", t: "SIDES" }, { v: "slide-y", t: "SCREEN EDGE" } ]
        current: revCard.rev.origin || "center"
        onChose: v => revCard.tab.setMotionBar("reveal", "origin", v)
    }
    Rectangle { visible: (revCard.rev.mode || "all") !== "all"; Layout.fillWidth: true; height: 1; color: Theme.hairline }
    CustomizerDisclosure { id: timingRow; visible: (revCard.rev.mode || "all") !== "all"; text: qsTr("Delays") }
    ColumnLayout {
        visible: (revCard.rev.mode || "all") !== "all" && timingRow.open
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                           value: revCard.rev.openDelayMs !== undefined ? Number(revCard.rev.openDelayMs) : 60
                           onMoved: v => revCard.tab.setMotionBar("reveal", "openDelayMs", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                           value: revCard.rev.closeDelayMs !== undefined ? Number(revCard.rev.closeDelayMs) : 650
                           onMoved: v => revCard.tab.setMotionBar("reveal", "closeDelayMs", v) }
    }
    TacticalToggle { visible: (revCard.rev.mode || "all") !== "all"; settingsRow: true; label: "Middle-click keeps the bar open"; checked: revCard.rev.clickPin !== false
                     onToggled: on => revCard.tab.setMotionBar("reveal", "clickPin", on) }
    CustomizerNote { visible: (revCard.rev.mode || "all") !== "all"; text: qsTr("Also show the whole bar for a moment on") }
    GridLayout {
        visible: (revCard.rev.mode || "all") !== "all"
        Layout.fillWidth: true; columnSpacing: 4; rowSpacing: 4; uniformCellWidths: true
        columns: width < 420 ? 2 : 4
        Repeater {
            model: [ { v: "notifications", t: "NOTIFICATIONS" }, { v: "volume", t: "VOLUME" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WORKSPACE" } ]
            CustomizerChoice {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.t; implicitHeight: 24
                active: revCard.revEvents.indexOf(modelData.v) >= 0
                onPicked: revCard.tab.toggleMotionEvent("reveal", modelData.v)
            }
        }
    }
}
