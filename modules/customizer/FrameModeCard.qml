pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// FrameModeCard (CHAM-27) — how each bar sits in the bezel, replacing the single MERGE toggle (Figma 09 §03).
//   FUSED     the frame's band is the bar (today's merged look)
//   TABS      thin rim; every island grows out of it as a tab (shape + depth below)
//   FLOATING  thin rim; the bar keeps its own islands, chassis and gaps inside the frame
// Per-island overrides live in the module inspector (ATTACH).
ColumnLayout {
    id: card
    spacing: 6
    readonly property var bz: (ShellState.geometry && ShellState.geometry.bezel) || ({})
    readonly property bool anyTabs: ShellState.frameModeOf("top") === "tabs" || ShellState.frameModeOf("bottom") === "tabs"
    readonly property var modes: [{ v: "fused", t: "FUSED" }, { v: "tabs", t: "TABS" }, { v: "floating", t: "FLOATING" }]

    CustomizerLabel { text: "HOW BARS SIT IN THE FRAME"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
    Repeater {
        model: [{ id: "top", t: "TOP BAR" }, { id: "bottom", t: "BOTTOM BAR" }]
        delegate: RowLayout {
            id: barRow
            required property var modelData
            Layout.fillWidth: true
            spacing: 8
            CustomizerLabel { text: barRow.modelData.t; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 72 }
            CustomizerPicker {
                Layout.fillWidth: true
                options: card.modes
                current: ShellState.frameModeOf(barRow.modelData.id)
                onChose: v => ShellState.set("geometry", "bezel.frameModes." + barRow.modelData.id, v)
            }
        }
    }
    CustomizerLabel { visible: card.anyTabs; text: "TAB SHOULDER"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
    CustomizerPicker {
        visible: card.anyTabs
        options: [{ v: "chamfer", t: "CHAMFER" }, { v: "round", t: "ROUND" }, { v: "square", t: "SQUARE" }]
        current: card.bz.tabShoulder || "chamfer"
        onChose: v => ShellState.set("geometry", "bezel.tabShoulder", v)
    }
    ParametricSlider {
        visible: card.anyTabs
        Layout.fillWidth: true; label: "TAB DEPTH"; from: 0; to: 64; step: 1; unit: "px"; displayScale: 1
        value: Number(card.bz.tabDepth) || 0
        onMoved: v => ShellState.set("geometry", "bezel.tabDepth", v)
    }
    CustomizerLabel {
        visible: card.anyTabs
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: Number(card.bz.tabDepth) > 0 ? "Tabs hang " + card.bz.tabDepth + "px from the rim." : "0 = as deep as the bar."
        color: Theme.muted; font.pixelSize: Theme.sizeXs
    }
}
