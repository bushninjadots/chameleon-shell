pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// GeometryTab — STYLE › SHAPE: shell-wide corners and borders (they shape bars, panels and the bezel).
// The notch bays are bar-specific and live in BAR › APPEARANCE (NotchesCard).
ColumnLayout {
    id: tab
    required property var ctx
    readonly property var shellStyle: ShellState.geometry.global || ({})
    readonly property string settingsTab: "look"
    Layout.fillWidth: true
    spacing: 16

    CustomizerCard {
        title: "Corners"
        description: "Radius rounds corners. Chamfer cuts them diagonally. Their angle changes the cut direction."
        badge: { const r = tab.ctx.g("cornerRadius") || 0, c = tab.ctx.g("chamferSize") || 0; return c > 0 && r > 0 ? "FILLET" : c > 0 ? "CHAMFER " + c : r >= 99 ? "PILL" : "R" + r }
        CustomizerPicker {
            label: qsTr("Corner preset")
            options: [ { v: "square", t: "SQUARE" }, { v: "soft", t: "SOFT 8" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CHAMFER" }, { v: "fillet", t: "FILLET" } ]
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
            CustomizerSlider { Layout.fillWidth: true; label: "Shell corner radius"; enabled: (tab.ctx.g("cornerRadius") || 0) < 99; to: 14; step: 1; unit: "px"; displayScale: 1; value: Math.min(14, tab.ctx.g("cornerRadius") || 0); onMoved: v => tab.ctx.setG("cornerRadius", v) }
            // Geometry.js clamps a chamfer to 45% of the smaller dimension at draw time and AdaptiveContainer
            // caps island bars at 8, so 24 is a safe UI ceiling that still covers the 10/12 preset and quick-look cuts.
            CustomizerSlider { Layout.fillWidth: true; label: "Shell chamfer cut"; to: 24; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.g("chamferSize") || 0; onMoved: v => tab.ctx.setG("chamferSize", v) }
        }
        Rectangle { visible: (tab.ctx.g("chamferSize") || 0) > 0 && Ui.settingsAdvanced; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        CustomizerSlider { visible: (tab.ctx.g("chamferSize") || 0) > 0 && Ui.settingsAdvanced; Layout.fillWidth: true; label: "Corner angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1; value: tab.ctx.g("chamferAngle") || 45; onMoved: v => tab.ctx.setG("chamferAngle", v) }
    }

    CustomizerCard {
        title: "Shell borders"
        advanced: true
        description: "Set shell-wide outline defaults. For a single bar, use BAR. For the desktop bezel, use WINDOWS › FRAME."
        badge: (tab.shellStyle.border || "hairline").toUpperCase() + " · " + (tab.shellStyle.borderSize !== undefined ? tab.shellStyle.borderSize : 1) + "PX"
        CustomizerLabel { text: "BORDER STYLE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        // one enum, eight values: four structural forms and four finishes, in one 4×2 block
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
        CustomizerLabel { text: "SHELL BORDER COLOR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Border colour")
            options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" },
                       { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
            current: (ShellState.geometry.global || {}).borderColor || ""
            onChose: v => ShellState.set("geometry", "global.borderColor", v)
        }
        CustomizerSlider { Layout.fillWidth: true; label: "Border size"; enabled: (tab.shellStyle.border || "hairline") !== "none"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1; value: tab.shellStyle.borderSize !== undefined ? tab.shellStyle.borderSize : 1; onMoved: v => ShellState.set("geometry", "global.borderSize", v) }
    }
}
