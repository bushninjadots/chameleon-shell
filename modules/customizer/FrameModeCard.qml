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
        { v: "fused", t: "FUSED", hint: "The bezel itself forms the bar." },
        { v: "tabs", t: "TABS", hint: "Attached islands hang from the inner rim." },
        { v: "floating", t: "FLOATING", hint: "The bar has its own background and edge placement." }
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

    CustomizerLabel { text: "Bar attachment"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Repeater {
        model: [{ id: "top", t: "TOP BAR" }, { id: "bottom", t: "BOTTOM BAR" }]
        delegate: ColumnLayout {
            id: barRow
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                CustomizerLabel { text: barRow.modelData.t; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 72 }
                CustomizerPicker {
                    label: barRow.modelData.id === "top" ? qsTr("Frame mode (top)") : qsTr("Frame mode (bottom)")
                    options: card.isFrameless(barRow.modelData.id) ? card.floatingOnly : card.modes
                    current: ShellState.frameModeOf(barRow.modelData.id)
                    onChose: v => ShellState.set("geometry", "bezel.frameModes." + barRow.modelData.id, v)
                }
            }
            CustomizerLabel {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: {
                    const cfg = ShellState.bar(barRow.modelData.id)
                    const items = barRow.modelData.id === "top" ? card.topIslands : card.bottomIslands
                    const bar = BarGeometry.metrics(cfg, barRow.modelData.id === "bottom", {}, ShellState.barInFrame(barRow.modelData.id))
                    if (!bar.active) return "Bar hidden"
                    if (card.isFrameless(barRow.modelData.id)) return qsTr("Frameless bars always float: choose another shape in BAR › APPEARANCE to reuse them.")
                    if (bar.ruler) {
                        const mode = ShellState.frameModeOf(barRow.modelData.id)
                        if (mode === "fused") return "Ruler uses the bezel as its chassis"
                        if (mode === "tabs") return "Ruler has no tabs. Choose Fused to join it to the bezel."
                        return "Ruler uses its own chassis"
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
    CustomizerLabel { visible: card.anyTabs; text: "Tab shoulder"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Tab shoulder")
        visible: card.anyTabs
        options: [{ v: "chamfer", t: "CHAMFER" }, { v: "round", t: "ROUND" }, { v: "square", t: "SQUARE" }]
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
        text: Number(card.bz.tabDepth) > 0 ? "Requested depth: " + card.bz.tabDepth + " px. Tabs also fit the full bar height." : "0 makes each tab as deep as its bar."
        color: Theme.muted; font.pixelSize: Theme.sizeRead
    }
}
