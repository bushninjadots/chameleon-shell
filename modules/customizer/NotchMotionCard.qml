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
    description: "Choose a notch shape or attachment first. Depth and width control how far a bay expands; peek events open it temporarily."
    badge: { const b = (nmCard.tab.motionBar().notchMotion || {}).behavior || "static"
             return ({ static: "ALWAYS", "fold-in": "FOLD-IN", extend: "EXTEND", "fold-away": "FOLD-AWAY" })[b] || b.toUpperCase() }
    open: false
    readonly property var nm: nmCard.tab.motionBar().notchMotion || ({})
    readonly property var nmEvents: Array.isArray(nm.peekOnEvents) ? nm.peekOnEvents : []
    readonly property var nmMods: Array.isArray(nm.modules) ? nm.modules : []
    readonly property string edgeMode: ShellState.frameModeOf(nmCard.tab.motionBarId)
    readonly property bool canMorph: nmCard.tab.motionCanMorph

    RowLayout {
        Layout.fillWidth: true; spacing: 4
        CustomizerChoice { text: "TOP BAR"; active: nmCard.tab.motionBarId === "top"; onPicked: nmCard.tab.selectMotionBar("top") }
        CustomizerChoice { text: "BOT BAR"; active: nmCard.tab.motionBarId === "bottom"; onPicked: nmCard.tab.selectMotionBar("bottom") }
        CustomizerChoice { text: Ui.previewNotch ? "● PREVIEWING" : "PREVIEW"; active: Ui.previewNotch; enabled: nmCard.canMorph && (nmCard.nm.behavior || "static") !== "static"; onPicked: { Ui.previewNotchBarId = nmCard.tab.motionBarId; Ui.previewNotch = !Ui.previewNotch } }
    }
    CustomizerLabel {
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: nmCard.canMorph ? "Notch behavior" : nmCard.edgeMode === "tabs"
            ? "Tabs extend through bezel settings in the module inspector. Choose Floating or Fused for notch morphing."
            : "Enable the bar and choose a Notch shape or Center Notch edge placement to preview this motion."
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerPicker {
        label: qsTr("Notch behaviour")
        options: [ { v: "static", t: "ALWAYS" }, { v: "fold-in", t: "FOLD-IN" }, { v: "extend", t: "EXTEND" }, { v: "fold-away", t: "FOLD-AWAY" } ]
        current: nmCard.nm.behavior || "static"
        onChose: v => nmCard.tab.setMotionBar("notchMotion", "behavior", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Notch trigger")
        visible: (nmCard.nm.behavior || "static") !== "static"
        options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENTS" } ]
        current: nmCard.nm.trigger || "hover+click"
        onChose: v => nmCard.tab.setMotionBar("notchMotion", "trigger", v)
    }
    property bool showNotchTiming: false
    Rectangle { visible: (nmCard.nm.behavior || "static") !== "static"; Layout.fillWidth: true; height: 1; color: Theme.hairline }
    Item {
        visible: (nmCard.nm.behavior || "static") !== "static"; Layout.fillWidth: true; height: 22
        RowLayout {
            anchors.fill: parent; spacing: 6
            CustomizerLabel { text: nmCard.showNotchTiming ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerLabel { text: qsTr("SIZE & DELAY TIMING"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle notch timing"); onClicked: nmCard.showNotchTiming = !nmCard.showNotchTiming }
    }
    ColumnLayout {
        visible: (nmCard.nm.behavior || "static") !== "static" && nmCard.showNotchTiming
        Layout.fillWidth: true; spacing: 8
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Extended depth"; from: 8; to: 48; step: 2; unit: "px"; displayScale: 1
                               value: nmCard.nm.extendDepth !== undefined ? Number(nmCard.nm.extendDepth) : 22
                               onMoved: v => nmCard.tab.setMotionBar("notchMotion", "extendDepth", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Extended width"; from: 0; to: 260; step: 10; unit: "px"; displayScale: 1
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
            CustomizerSlider { Layout.fillWidth: true; label: "Notch hold time"; from: 1000; to: 8000; step: 200; unit: "ms"; displayScale: 1
                               value: nmCard.nm.peekHoldMs !== undefined ? Number(nmCard.nm.peekHoldMs) : 3000
                               onMoved: v => nmCard.tab.setMotionBar("notchMotion", "peekHoldMs", v) }
        }
    }
    RowLayout {
        visible: (nmCard.nm.behavior || "static") !== "static"
        Layout.fillWidth: true; spacing: 3
        CustomizerLabel { text: "SHOW ON"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        Repeater {
            model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
            CustomizerChoice {
                required property var modelData
                // Notch text shows these as a small line instead, so the full open is skipped
                readonly property bool byText: (modelData.v === "notifications" && (nmCard.nm.ticker || {}).notifications !== false)
                    || (modelData.v === "music" && (nmCard.nm.ticker || {}).music !== false)
                text: byText ? modelData.t + " → TEXT" : modelData.t; implicitHeight: 24
                interactive: !byText
                hint: byText ? "Shown as a line by Notch text below. Turn it off there to open the notch fully." : ""
                active: !byText && nmCard.nmEvents.indexOf(modelData.v) >= 0
                onPicked: nmCard.tab.toggleMotionEvent("notchMotion", modelData.v)
            }
        }
    }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "NOTCH BAY MODULES (CLICK TO MOVE IN/OUT)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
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
