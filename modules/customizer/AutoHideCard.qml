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
    description: "Choose what stays visible, then set what reveals the other sections. Linger is how long they stay open after you leave."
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
        CustomizerChoice { text: "BOT BAR"; active: revCard.tab.motionBarId === "bottom"; onPicked: revCard.tab.selectMotionBar("bottom") }
        CustomizerChoice { text: Ui.previewBarReveal ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewBarReveal; enabled: (revCard.rev.mode || "all") !== "all"; onPicked: { Ui.previewRevealBarId = revCard.tab.motionBarId; Ui.previewBarReveal = !Ui.previewBarReveal } }
    }
    CustomizerLabel { text: "VISIBLE AT REST"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Visible at rest")
        options: [ { v: "all", t: "ALL" }, { v: "center", t: "CENTER" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" },
                   { v: "center-left", t: "C+L" }, { v: "center-right", t: "C+R" }, { v: "edges", t: "EDGES" } ]
        current: revCard.rev.mode || "all"
        onChose: v => revCard.tab.setMotionBar("reveal", "mode", v)
    }
    CustomizerLabel { visible: (revCard.rev.mode || "all") !== "all"; text: "REVEAL TRIGGER & SLIDE ORIGIN"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Reveal trigger")
        visible: (revCard.rev.mode || "all") !== "all"
        options: [ { v: "pinned", t: "HOVER PINNED" }, { v: "module", t: "HOVER MODULE" }, { v: "edge", t: "SCREEN EDGE" } ]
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
        label: qsTr("Slide origin")
        visible: (revCard.rev.mode || "all") !== "all"
        options: [ { v: "center", t: "FROM CENTER" }, { v: "edge", t: "FROM SIDES" }, { v: "slide-y", t: "TOP / BOT" } ]
        current: revCard.rev.origin || "center"
        onChose: v => revCard.tab.setMotionBar("reveal", "origin", v)
    }
    property bool showTiming: false
    Rectangle { visible: (revCard.rev.mode || "all") !== "all"; Layout.fillWidth: true; height: 1; color: Theme.hairline }
    Item {
        visible: (revCard.rev.mode || "all") !== "all"; Layout.fillWidth: true; height: 22
        RowLayout {
            anchors.fill: parent; spacing: 6
            CustomizerLabel { text: revCard.showTiming ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerLabel { text: qsTr("DELAY TIMING"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle delay timing"); onClicked: revCard.showTiming = !revCard.showTiming }
    }
    ColumnLayout {
        visible: (revCard.rev.mode || "all") !== "all" && revCard.showTiming
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                           value: revCard.rev.openDelayMs !== undefined ? Number(revCard.rev.openDelayMs) : 60
                           onMoved: v => revCard.tab.setMotionBar("reveal", "openDelayMs", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                           value: revCard.rev.closeDelayMs !== undefined ? Number(revCard.rev.closeDelayMs) : 650
                           onMoved: v => revCard.tab.setMotionBar("reveal", "closeDelayMs", v) }
    }
    GridLayout {
        id: peekGrid
        visible: (revCard.rev.mode || "all") !== "all"
        Layout.fillWidth: true; columnSpacing: 4; rowSpacing: 4
        columns: width < 460 ? 4 : 5             // narrow: the toggle takes a line of its own
        TacticalToggle { Layout.columnSpan: peekGrid.columns === 5 ? 1 : 4; settingsRow: true; label: "Mid-click pin"; checked: revCard.rev.clickPin !== false
                         onToggled: on => revCard.tab.setMotionBar("reveal", "clickPin", on) }
        Repeater {
            model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
            CustomizerChoice {
                required property var modelData
                text: modelData.t; implicitHeight: 24
                active: revCard.revEvents.indexOf(modelData.v) >= 0
                onPicked: revCard.tab.toggleMotionEvent("reveal", modelData.v)
            }
        }
    }
}
