pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog
// TopBarCard — BAR › LAYOUT: the top bar's shape, fill, edge placement, size and gaps.
CustomizerCard {
    id: topCard
    required property var tab
    Layout.fillWidth: true
    visible: topCard.tab.classicBar
    title: "Top bar"
    description: "Frameless puts modules directly on the wallpaper. Choose Islands for separate groups or Pill for one rounded bar."
    badge: topCard.tab.topMetrics.shape.toUpperCase() + " · " + ShellState.frameModeOf("top").toUpperCase()
    CustomizerLabel { text: "BAR SHAPE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerFlowPicker {
        label: qsTr("Bar shape")
        options: [ { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" }, { v: "notch", t: "NOTCH" }, { v: "full", t: "FULL" }, { v: "cutout", t: "CUTOUT" }, { v: "pill-only", t: "PILL ONLY" } ]
        current: topCard.tab.topMetrics.shape
        onChose: v => {
            if (v === "notch" && !(topCard.tab.ctx.bar().notches || []).length)
                topCard.tab.ctx.setBar("notches", [Object.assign({ edge: "bottom" }, Catalog.newNotch)])
            topCard.tab.ctx.setBar("shape", v)
        }
        // the notch shape also seeds a notch; resetting the shape alone is the honest minimum
        resetAction: () => topCard.tab.ctx.setBar("shape", "islands")
    }
    BarAppearance { barId: "top"; single: topCard.tab.topMetrics.single || topCard.tab.topMetrics.shape === "pill-only"; frameless: topCard.tab.topMetrics.shape === "frameless" }
    CustomizerLabel { text: ShellState.barInFrame("top") ? "EDGE PLACEMENT: FLUSH (" + ShellState.frameModeOf("top").toUpperCase() + ")" : "EDGE PLACEMENT"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Bar edge placement")
        enabled: !ShellState.barInFrame("top")
        options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "FLUSH EDGE" }, { v: "center-flush", t: "CENTER NOTCH" } ]
        current: topCard.tab.topMetrics.attach
        onChose: v => topCard.tab.ctx.setBar("attach", v)
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Height"; from: 22; to: 46; step: 1; unit: "px"; displayScale: 1; value: topCard.tab.topMetrics.height; onMoved: v => topCard.tab.ctx.setBar("height", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Outer gap"; enabled: ShellState.frameModeOf("top") !== "fused"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1; value: topCard.tab.ctx.bar().gapsOut !== undefined ? topCard.tab.ctx.bar().gapsOut : 6; onMoved: v => topCard.tab.ctx.setBar("gapsOut", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Split gap"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1; value: topCard.tab.ctx.bar().islandGap !== undefined ? topCard.tab.ctx.bar().islandGap : 8; onMoved: v => topCard.tab.ctx.setBar("islandGap", v) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 10
        TacticalToggle { settingsRow: true;
            label: "Top bar"; checked: topCard.tab.ctx.bar().enabled !== false
            onToggled: on => {
                const botOff = !topCard.tab.bottomVisible
                if (!on && botOff) topCard.tab.ctx.risky("Both top & bottom bars disabled", () => topCard.tab.ctx.setBar("enabled", false))
                else topCard.tab.ctx.setBar("enabled", on)
            }
        }
        TacticalToggle { settingsRow: true;
            label: "Reserve edge"; enabled: !ShellState.barInFrame("top"); checked: topCard.tab.ctx.bar().exclusiveZone !== false
            onToggled: on => on ? topCard.tab.ctx.setBar("exclusiveZone", true) : topCard.tab.ctx.risky("Exclusive zone disabled", () => topCard.tab.ctx.setBar("exclusiveZone", false))
        }
    }
}
