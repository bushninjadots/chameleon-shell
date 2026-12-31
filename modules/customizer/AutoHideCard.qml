pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// AutoHideCard — BAR › LAYOUT: hide a whole bar until the pointer comes to its edge, or keep only a part of it visible (top or bottom bar).
CustomizerCard {
    id: revCard
    required property var tab
    Layout.fillWidth: true
    title: "Auto-hide"
    searchWords: "reveal hover pin delay slide out edge"
    description: "Hide a whole bar until you point at its edge, or keep only a part of it visible."
    badge: mode === "all" ? "OFF" : away ? "HIDES" : "SHOWS " + mode.toUpperCase()
    open: false
    // a side bar is shown or hidden as a whole; the other cards of this page know the top and the bottom bar only
    property string side: ""
    readonly property string barId: side || revCard.tab.motionBarId
    readonly property var rev: ShellState.bar(barId).reveal || ({})
    readonly property string mode: rev.mode || "all"
    readonly property bool away: mode === "none"
    readonly property bool parts: !away && mode !== "all"
    function put(key, v) { ShellState.set("layout", "bars." + revCard.barId + ".reveal." + key, v) }
    function pick(id) { Ui.previewBarReveal = false; side = id === "left" || id === "right" ? id : ""; if (!side) revCard.tab.selectMotionBar(id) }
    readonly property var revEvents: Array.isArray(rev.peekOnEvents) ? rev.peekOnEvents : []
    readonly property var barModKeys: {
        const b = revCard.tab.motionBar(), out = []
        for (const s of ["left", "center", "right"]) for (const k of (b[s] || [])) if (out.indexOf(k) < 0) out.push(k)
        return out
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Which bar")
        options: [ { v: "top", t: "TOP" }, { v: "bottom", t: "BOTTOM" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" } ]
        current: revCard.barId
        onChose: v => revCard.pick(v)
    }
    TacticalToggle { settingsRow: true; label: qsTr("Hide the whole bar"); checked: revCard.away; onToggled: on => revCard.put("mode", on ? "none" : "all") }
    TacticalToggle { visible: revCard.away; settingsRow: true; label: qsTr("Slide out when the pointer comes near"); checked: revCard.rev.byPointer !== false
                     onToggled: on => revCard.put("byPointer", on) }
    CustomizerSlider { visible: revCard.away && revCard.rev.byPointer !== false; Layout.fillWidth: true; label: qsTr("How near"); from: 1; to: 80; step: 1; unit: "px"; displayScale: 1
                       value: revCard.rev.reach !== undefined ? Number(revCard.rev.reach) : 8
                       onMoved: v => revCard.put("reach", v) }
    CustomizerNote { visible: revCard.away; text: revCard.rev.byPointer !== false
        ? qsTr("Measured from the edge of the screen. Windows get the room of the bar, and it slides out over them. Clicks that near to the edge go to the bar, so keep the number small.")
        : qsTr("Then only shortcuts, its panels and what you choose below bring it out.") }
    CustomizerChoice { Layout.fillWidth: true; visible: revCard.mode !== "all"; text: Ui.previewBarReveal ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewBarReveal
                       onPicked: { Ui.previewRevealBarId = revCard.barId; Ui.previewBarReveal = !Ui.previewBarReveal } }
    CustomizerFlowPicker {
        showLabel: true
        visible: !revCard.away && revCard.side === ""
        label: qsTr("Visible at rest")
        options: [ { v: "all", t: "ALL" }, { v: "center", t: "CENTER" }, { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" },
                   { v: "center-left", t: "CENTER + LEFT" }, { v: "center-right", t: "CENTER + RIGHT" }, { v: "edges", t: "EDGES" } ]
        current: revCard.rev.mode || "all"
        onChose: v => revCard.put("mode", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("What brings back the rest")
        visible: revCard.parts
        options: [ { v: "pinned", t: "HOVER VISIBLE PART" }, { v: "module", t: "HOVER ONE MODULE" }, { v: "edge", t: "SCREEN EDGE" } ]
        current: revCard.rev.trigger || "pinned"
        onChose: v => revCard.put("trigger", v)
    }
    Flow {
        visible: revCard.parts && (revCard.rev.trigger || "pinned") === "module"
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: revCard.barModKeys
            CustomizerChoice {
                required property string modelData
                Layout.fillWidth: false; implicitWidth: Math.max(46, captionWidth + 14); implicitHeight: 24
                text: revCard.tab.modLabel(modelData)
                active: revCard.rev.triggerModule === modelData
                onPicked: revCard.put("triggerModule", modelData)
            }
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Slides in from")
        visible: revCard.parts
        options: [ { v: "center", t: "CENTER" }, { v: "edge", t: "SIDES" }, { v: "slide-y", t: "SCREEN EDGE" } ]
        current: revCard.rev.origin || "center"
        onChose: v => revCard.put("origin", v)
    }
    CustomizerMore {
        visible: revCard.mode !== "all"
        text: qsTr("Delays")
        CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                           value: revCard.rev.openDelayMs !== undefined ? Number(revCard.rev.openDelayMs) : 60
                           onMoved: v => revCard.put("openDelayMs", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                           value: revCard.rev.closeDelayMs !== undefined ? Number(revCard.rev.closeDelayMs) : 650
                           onMoved: v => revCard.put("closeDelayMs", v) }
    }
    TacticalToggle { visible: revCard.mode !== "all" && revCard.side === ""; settingsRow: true; label: "Middle-click keeps the bar open"; checked: revCard.rev.clickPin !== false
                     onToggled: on => revCard.put("clickPin", on) }
    CustomizerNote { visible: revCard.mode !== "all" && revCard.side === ""; text: qsTr("Also show the whole bar for a moment on") }
    GridLayout {
        visible: revCard.mode !== "all" && revCard.side === ""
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
