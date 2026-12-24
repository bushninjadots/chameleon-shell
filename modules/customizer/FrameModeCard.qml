pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry

// FrameModeCard (CHAM-27) — how each bar sits in the bezel, replacing the single MERGE toggle (Figma 09 §03).
//   FUSED     the frame's band is the bar (today's merged look)
//   TABS      thin rim; every island grows out of it as a tab (shape + depth below)
//   FLOATING  thin rim; the bar keeps its own islands, chassis and gaps inside the frame
// Per-island overrides live in the module inspector (ATTACH).
ColumnLayout {
    id: card
    spacing: 8
    readonly property var bz: (ShellState.geometry && ShellState.geometry.bezel) || ({})
    readonly property var modes: [
        { v: "fused", t: "FUSED", hint: "The bar is part of the frame." },
        { v: "tabs", t: "TABS", hint: "Each group of modules hangs from the frame as a tab." },
        { v: "floating", t: "FLOATING", hint: "The bar keeps its own background inside the frame." }
    ]
    readonly property var floatingOnly: modes.filter(mode => mode.v === "floating")
    readonly property var topIslands: islands("top")
    readonly property var bottomIslands: islands("bottom")
    readonly property bool anyTabs: topIslands.concat(bottomIslands).some(island => island.effective === "tab")

    function islands(id) {
        return BarGeometry.frameIslands(ShellState.bar(id), id, ShellState.frameModeOf(id), bz, ShellState.layout.moduleOverrides || {})
    }

    // ShellState.frameModeOf() forces "floating" for these bars, so FUSED/TABS would be dead options.
    function isFrameless(id) {
        if (!(ShellState.bezelWidth > 0)) return false
        return id === "top" ? ShellState.bar(id).shape === "frameless" : ShellState.bar(id).mode === "frameless"
    }

    CustomizerLabel { text: "How each bar joins the frame"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Repeater {
        model: [{ id: "top", t: "TOP BAR" }, { id: "bottom", t: "BOTTOM BAR" }].concat(ShellState.bezelWidth > 0 ? [{ id: "left", t: "LEFT BAR" }, { id: "right", t: "RIGHT BAR" }].filter(o => BarGeometry.railWidth(ShellState.bar(o.id)) > 0) : [])
        delegate: ColumnLayout {
            id: barRow
            required property var modelData
            readonly property bool side: modelData.id === "left" || modelData.id === "right"
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                CustomizerLabel { text: barRow.modelData.t; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 72 }
                CustomizerPicker {
                    label: qsTr("Frame mode (%1)").arg(barRow.modelData.id)
                    options: card.isFrameless(barRow.modelData.id) ? card.floatingOnly : barRow.side ? card.modes.filter(m => m.v !== "tabs") : card.modes
                    current: ShellState.frameModeOf(barRow.modelData.id)
                    onChose: v => ShellState.set("geometry", "bezel.frameModes." + barRow.modelData.id, v)
                }
            }
            CustomizerLabel {
                visible: !barRow.side
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: {
                    if (barRow.side) return ""
                    const cfg = ShellState.bar(barRow.modelData.id)
                    const items = barRow.modelData.id === "top" ? card.topIslands : card.bottomIslands
                    const bar = BarGeometry.metrics(cfg, barRow.modelData.id === "bottom", {}, ShellState.barInFrame(barRow.modelData.id))
                    if (!bar.active) return "Bar hidden"
                    if (card.isFrameless(barRow.modelData.id)) return qsTr("Frameless bars always float: choose another shape in BAR › LAYOUT to reuse them.")
                    if (bar.ruler) {
                        const mode = ShellState.frameModeOf(barRow.modelData.id)
                        if (mode === "fused") return "The ruler is part of the frame"
                        if (mode === "tabs") return "The ruler has no tabs. Choose FUSED to join it to the frame."
                        return "The ruler has its own background"
                    }
                    const tabs = items.filter(island => island.effective === "tab")
                    if (!tabs.length) return bar.single ? "One-piece bar" : "No attached tabs"
                    return tabs.length + (tabs.length === 1 ? " attached tab" : " attached tabs")
                        + " · deepest " + Math.max(...tabs.map(island => island.depth)) + " px"
                }
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Tab corners")
        visible: card.anyTabs
        options: [{ v: "chamfer", t: "CUT" }, { v: "round", t: "ROUND" }, { v: "square", t: "SQUARE" }]
        current: card.bz.tabShoulder || "chamfer"
        onChose: v => ShellState.set("geometry", "bezel.tabShoulder", v)
    }
    CustomizerSlider {
        visible: card.anyTabs
        Layout.fillWidth: true; label: "Tab depth"; from: 0; to: 64; step: 1; unit: "px"; displayScale: 1
        value: Number(card.bz.tabDepth) || 0
        onMoved: v => ShellState.set("geometry", "bezel.tabDepth", v)
    }
    CustomizerLabel {
        visible: card.anyTabs
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: Number(card.bz.tabDepth) > 0 ? "Tabs are never shorter than the bar needs." : "At 0 each tab is as deep as its bar."
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
}
