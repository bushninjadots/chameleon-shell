pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// GeometryTab — THEME › CORNERS & GLASS: shell-wide corners and borders (they shape bars, panels and the bezel).
// The notch bays are bar-specific and live in BAR › NOTCH & PILL (NotchesCard).
ColumnLayout {
    id: tab
    required property var ctx
    readonly property var shellStyle: ShellState.geometry.global || ({})
    readonly property string settingsTab: "look"
    Layout.fillWidth: true
    spacing: 16

    CustomizerCard {
        title: "Corners"
        searchWords: "radius chamfer fillet"
        description: "Round the corners, cut them off diagonally, or both."
        badge: { const r = tab.ctx.g("cornerRadius") || 0, c = tab.ctx.g("chamferSize") || 0; return c > 0 && r > 0 ? "ROUNDED CUT" : c > 0 ? "CUT " + c : r >= 99 ? "PILL" : r + " PX" }
        CustomizerPicker {
            showLabel: true
            label: qsTr("Corner preset")
            options: [ { v: "square", t: "SQUARE" }, { v: "soft", t: "SOFT" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CUT" }, { v: "fillet", t: "ROUNDED CUT" } ]
            current: { const r = tab.ctx.g("cornerRadius") || 0, c = tab.ctx.g("chamferSize") || 0
                       return c > 0 && r > 0 ? "fillet" : c > 0 ? "chamfer" : r >= 99 ? "pill" : r > 0 ? "soft" : "square" }
            onChose: v => {
                const m = { square: [0, 0], soft: [8, 0], pill: [999, 0], chamfer: [0, 8], fillet: [6, 8] }[v]
                tab.ctx.setG("cornerRadius", m[0]); tab.ctx.setG("chamferSize", m[1])
            }
            // radius + chamfer are one shape; resetting one of them leaves a fillet nobody asked for
            resetAction: () => { tab.ctx.setG("cornerRadius", 4); tab.ctx.setG("chamferSize", 0) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Corner rounding"; enabled: (tab.ctx.g("cornerRadius") || 0) < 99; to: 14; step: 1; unit: "px"; displayScale: 1; value: Math.min(14, tab.ctx.g("cornerRadius") || 0); onMoved: v => tab.ctx.setG("cornerRadius", v) }
            // Geometry.js clamps a chamfer to 45% of the smaller dimension at draw time and AdaptiveContainer
            // caps island bars at 8, so 24 is a safe UI ceiling that still covers the 10/12 preset and quick-look cuts.
            CustomizerSlider { Layout.fillWidth: true; label: "Corner cut"; to: 24; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.g("chamferSize") || 0; onMoved: v => tab.ctx.setG("chamferSize", v) }
        }
        Rectangle { visible: (tab.ctx.g("chamferSize") || 0) > 0 && Ui.settingsAdvanced; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        CustomizerSlider { visible: (tab.ctx.g("chamferSize") || 0) > 0 && Ui.settingsAdvanced; Layout.fillWidth: true; label: "Cut angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1; value: tab.ctx.g("chamferAngle") || 45; onMoved: v => tab.ctx.setG("chamferAngle", v) }
    }

    CustomizerCard {
        title: "Shell borders"
        advanced: true
        description: "The outline of every bar and panel. For one bar, use BAR › STYLE. For the frame around the screen, use BAR › SCREEN FRAME."
        badge: (tab.shellStyle.border || "hairline").toUpperCase() + " · " + (tab.shellStyle.borderSize !== undefined ? tab.shellStyle.borderSize : 1) + "PX"
        LinesOffNote { text: qsTr("The shell draws no borders now, shadows hold everything. Stepped still gives the bars their step; the rest shows when the lines are back.") }
        CustomizerLabel { text: "Border style"; color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
        // one enum, seven values: three structural forms and four finishes
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            rowSpacing: 3
            columnSpacing: 3
            Repeater {
                model: [ { v: "hairline", t: "HAIRLINE" }, { v: "double-bevel", t: "BEVEL" }, { v: "stepped", t: "STEPPED" },
                         { v: "accent", t: "ACCENT" }, { v: "glow", t: "GLOW" }, { v: "dashed", t: "DASHED" }, { v: "none", t: "NONE" } ]
                CustomizerChoice {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.t
                    active: (tab.shellStyle.border || "hairline") === modelData.v
                    onPicked: ShellState.set("geometry", "global.border", modelData.v)
                }
            }
        }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Colour: THEME › COLOURS & TEXT › Borders & outlines"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
        CustomizerSlider { Layout.fillWidth: true; label: "Border size"; enabled: (tab.shellStyle.border || "hairline") !== "none"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1; value: tab.shellStyle.borderSize !== undefined ? tab.shellStyle.borderSize : 1; onMoved: v => ShellState.set("geometry", "global.borderSize", v) }
    }
}
