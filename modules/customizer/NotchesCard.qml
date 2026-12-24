pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry
import "../bar/ModuleCatalog.js" as Catalog

// NotchesCard — BAR › NOTCH & PILL: the classic top bar's notch bays (count, position, size, the modules inside).
CustomizerCard {
    id: tab
    required property var ctx
    readonly property string bezelMode: ShellState.frameModeOf("top")
    readonly property var topMetrics: BarGeometry.metrics(ctx.bar(), false, ShellState.screenProfile(ctx.screenNow?.name || ""), ShellState.barInFrame("top"))
    readonly property bool drawsBays: bezelMode !== "tabs" && topMetrics.single && topMetrics.shape === "notch"
    // classic bar only: a themed bar style has no notch bays
    visible: (ShellState.layout.barStyle || "classic") === "classic" && tab.topMetrics.shape === "notch"
    title: "Notches"
    description: tab.drawsBays ? "Position measures from the left. Width, depth and radius are in pixels." : tab.bezelMode === "tabs" ? "With the screen frame in TABS mode there are no notches. Choose FUSED or FLOATING in BAR › SCREEN FRAME." : "Select the Notch bar shape and use Floating or Flush edge placement to edit these bays."
    badge: tab.drawsBays ? (tab.ctx.bar().notches || []).length + " NOTCHES" : ""
    RowLayout {
        visible: tab.drawsBays
        Layout.fillWidth: true
        CustomizerLabel { text: "How many"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
        CustomizerChoice { text: "−"; hint: "Remove the last notch"; enabled: (tab.ctx.bar().notches || []).length > 0; Layout.fillWidth: false; implicitWidth: 26
                           onPicked: tab.ctx.setBar("notches", (tab.ctx.bar().notches || []).slice(0, -1)) }
        CustomizerLabel { text: (tab.ctx.bar().notches || []).length; font.pixelSize: Theme.sizeLg; Layout.preferredWidth: 30; horizontalAlignment: Text.AlignHCenter }
        CustomizerChoice { text: "+"; hint: "Add a notch, up to four"; enabled: (tab.ctx.bar().notches || []).length < 4; Layout.fillWidth: false; implicitWidth: 26
                           onPicked: { const n = (tab.ctx.bar().notches || []).slice(); if (n.length < 4) { n.push(Object.assign({}, Catalog.newNotch, { edge: "bottom", pos: [0.5, 0.82, 0.18, 0.66][n.length] })); tab.ctx.setBar("notches", n) } } }
    }
    Repeater {
        model: tab.drawsBays ? (tab.ctx.bar().notches || []).length : 0
        Rectangle {
            id: nrow
            required property int index
            readonly property var modelData: (tab.ctx.bar().notches || [])[index] || ({ pos: 0.5, width: 0, depth: 0 })
            // slope follows depth (AGENTS.md: slope = depth) unless the user set a slope of their own: a slope equal
            // to the old depth is still coupled, anything else is a deliberate shape and stays put
            function upd(k, v) {
                const n = ShellState.clone(tab.ctx.bar().notches)
                const wasCoupled = k === "depth" && n[index].slope === n[index].depth
                n[index][k] = v
                if (wasCoupled) n[index].slope = v
                tab.ctx.setBar("notches", n)
            }
            Layout.fillWidth: true; implicitHeight: ncol.implicitHeight + 8
            color: "transparent"
            ColumnLayout {
                id: ncol; x: 6; y: 4; width: parent.width - 12; spacing: 3
                CustomizerLabel { text:  "Notch " + (nrow.index + 1) + " · " + Math.round(nrow.modelData.pos * 100) + "%  ·  " + nrow.modelData.width + "×" + nrow.modelData.depth + "  r" + (nrow.modelData.radius || 0) }
                GridLayout {
                    columns: 2; uniformCellWidths: true; Layout.fillWidth: true; rowSpacing: 4; columnSpacing: 6
                    CustomizerSlider { Layout.fillWidth: true; resettable: false; label: "Position"; from: 0.05; to: 0.95; value: nrow.modelData.pos; onMoved: v => nrow.upd("pos", v) }
                    CustomizerSlider { Layout.fillWidth: true; resettable: false; label: "Width"; unit: "px"; displayScale: 1; from: 80; to: 600; step: 4; value: nrow.modelData.width; onMoved: v => nrow.upd("width", v) }
                    CustomizerSlider { Layout.fillWidth: true; resettable: false; label: "Depth"; unit: "px"; displayScale: 1; from: 8; to: 48; step: 1; value: nrow.modelData.depth; onMoved: v => nrow.upd("depth", v) }
                    CustomizerSlider { Layout.fillWidth: true; resettable: false; label: "Radius"; unit: "px"; displayScale: 1; from: 0; to: 20; step: 1; value: nrow.modelData.radius || 0; onMoved: v => nrow.upd("radius", v) }
                }
                NotchBayModules { ctx: tab.ctx; bayIndex: nrow.index; notch: nrow.modelData }
            }
        }
    }
}
