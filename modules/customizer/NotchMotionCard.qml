pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
// NotchMotionCard — BAR › NOTCH & PILL: how a notch bay opens, when, and which modules live in it.
CustomizerCard {
    id: nmCard
    required property var tab
    Layout.fillWidth: true
    title: "Notch motion"
    visible: nmCard.tab.motionHasNotches
    description: "How a notch opens, what opens it, and which modules live in it."
    badge: { const b = (nmCard.tab.motionBar().notchMotion || {}).behavior || "static"
             return ({ static: "STAYS PUT", "fold-in": "FOLD IN", extend: "EXTEND", "fold-away": "FOLD AWAY" })[b] || b.toUpperCase() }
    open: false
    readonly property var nm: nmCard.tab.motionBar().notchMotion || ({})
    readonly property var nmEvents: Array.isArray(nm.peekOnEvents) ? nm.peekOnEvents : []
    readonly property var nmMods: Array.isArray(nm.modules) ? nm.modules : []
    readonly property string edgeMode: ShellState.frameModeOf(nmCard.tab.motionBarId)
    readonly property bool canMorph: nmCard.tab.motionCanMorph

    RowLayout {
        Layout.fillWidth: true; spacing: 4
        CustomizerChoice { text: "TOP BAR"; active: nmCard.tab.motionBarId === "top"; onPicked: nmCard.tab.selectMotionBar("top") }
        CustomizerChoice { text: "BOTTOM BAR"; active: nmCard.tab.motionBarId === "bottom"; onPicked: nmCard.tab.selectMotionBar("bottom") }
        CustomizerChoice { text: Ui.previewNotch ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewNotch; enabled: nmCard.canMorph && (nmCard.nm.behavior || "static") !== "static"; onPicked: { Ui.previewNotchBarId = nmCard.tab.motionBarId; Ui.previewNotch = !Ui.previewNotch } }
    }
    CustomizerLabel {
        Layout.fillWidth: true; wrapMode: Text.Wrap
        visible: !nmCard.canMorph
        text: nmCard.edgeMode === "tabs"
            ? "With the screen frame in TABS mode the notch does not open. Choose FLOATING or FUSED in WINDOWS › FRAMES."
            : "Turn this bar on and give it the NOTCH shape or the CENTRE NOTCH placement in BAR › LAYOUT first."
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Notch behaviour")
        options: [ { v: "static", t: "STAYS PUT", hint: "The notch never moves" }, { v: "fold-in", t: "FOLD IN", hint: "Its modules fold in until you need them" }, { v: "extend", t: "EXTEND", hint: "The notch grows to show its modules" }, { v: "fold-away", t: "FOLD AWAY", hint: "The notch goes away until you need it" } ]
        current: nmCard.nm.behavior || "static"
        onChose: v => nmCard.tab.setMotionBar("notchMotion", "behavior", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Opens on")
        visible: (nmCard.nm.behavior || "static") !== "static"
        options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOVER, CLICK PINS" }, { v: "event", t: "EVENTS" } ]
        current: nmCard.nm.trigger || "hover+click"
        onChose: v => nmCard.tab.setMotionBar("notchMotion", "trigger", v)
    }
    Rectangle { visible: (nmCard.nm.behavior || "static") !== "static"; Layout.fillWidth: true; height: 1; color: Theme.hairline }
    CustomizerDisclosure { id: notchTimingRow; visible: (nmCard.nm.behavior || "static") !== "static"; text: qsTr("Size and delays") }
    ColumnLayout {
        visible: (nmCard.nm.behavior || "static") !== "static" && notchTimingRow.open
        Layout.fillWidth: true; spacing: 8
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Depth when open"; from: 8; to: 48; step: 2; unit: "px"; displayScale: 1
                               value: nmCard.nm.extendDepth !== undefined ? Number(nmCard.nm.extendDepth) : 22
                               onMoved: v => nmCard.tab.setMotionBar("notchMotion", "extendDepth", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Extra width when open"; from: 0; to: 260; step: 10; unit: "px"; displayScale: 1
                               value: nmCard.nm.extendWidth !== undefined ? Number(nmCard.nm.extendWidth) : 140
                               onMoved: v => nmCard.tab.setMotionBar("notchMotion", "extendWidth", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 600; step: 20; unit: "ms"; displayScale: 1
                               value: nmCard.nm.openDelayMs !== undefined ? Number(nmCard.nm.openDelayMs) : 60
                               onMoved: v => nmCard.tab.setMotionBar("notchMotion", "openDelayMs", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                               value: nmCard.nm.closeDelayMs !== undefined ? Number(nmCard.nm.closeDelayMs) : 650
                               onMoved: v => nmCard.tab.setMotionBar("notchMotion", "closeDelayMs", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Stays open after an event"; from: 1000; to: 8000; step: 200; unit: "ms"; displayScale: 1
                               value: nmCard.nm.peekHoldMs !== undefined ? Number(nmCard.nm.peekHoldMs) : 3000
                               onMoved: v => nmCard.tab.setMotionBar("notchMotion", "peekHoldMs", v) }
        }
    }
    CustomizerNote { visible: (nmCard.nm.behavior || "static") !== "static"; text: qsTr("Also open for a moment on") }
    GridLayout {
        visible: (nmCard.nm.behavior || "static") !== "static"
        Layout.fillWidth: true; columnSpacing: 4; rowSpacing: 4; uniformCellWidths: true
        columns: width < 520 ? 2 : 4
        Repeater {
            model: [ { v: "notifications", t: "NOTIFICATIONS" }, { v: "volume", t: "VOLUME" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WORKSPACE" } ]
            CustomizerChoice {
                required property var modelData
                Layout.fillWidth: true
                // Notch text shows these as a small line instead, so the full open is skipped
                readonly property bool byText: (modelData.v === "notifications" && (nmCard.nm.ticker || {}).notifications !== false)
                    || (modelData.v === "music" && (nmCard.nm.ticker || {}).music !== false)
                text: byText ? modelData.t + " (AS TEXT)" : modelData.t; implicitHeight: 24
                interactive: !byText
                hint: byText ? "Shown as a line by Notch text below. Turn it off there to open the notch fully." : ""
                active: !byText && nmCard.nmEvents.indexOf(modelData.v) >= 0
                onPicked: nmCard.tab.toggleMotionEvent("notchMotion", modelData.v)
            }
        }
    }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Modules in the notch (click one to move it in or out)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Flow {
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: nmCard.tab.allModKeys
            CustomizerChoice {
                required property string modelData
                Layout.fillWidth: false; implicitWidth: Math.max(48, captionWidth + 14); implicitHeight: 24
                text: nmCard.tab.modLabel(modelData)
                active: nmCard.nmMods.indexOf(modelData) >= 0
                onPicked: ShellState.toggleNotchModule(nmCard.tab.motionBarId, modelData, true)
            }
        }
    }
}
