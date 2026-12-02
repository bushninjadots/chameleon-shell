pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry

ColumnLayout {
    id: tab
    required property var ctx
    readonly property var shellStyle: ShellState.geometry.global || ({})
    readonly property string settingsTab: "bar"
    Layout.fillWidth: true
    spacing: 16
    readonly property string bezelMode: ShellState.frameModeOf("top")
    readonly property var topMetrics: BarGeometry.metrics(ctx.bar(), false, ShellState.screenProfile(ctx.screenNow?.name || ""), ShellState.barInFrame("top"))
    readonly property bool drawsBays: bezelMode !== "tabs" && topMetrics.single && topMetrics.shape === "notch"

    CustomizerCard {
        title: "Corners"
        description: "Radius rounds corners. Chamfer cuts them diagonally. Their angle changes the cut direction."
        badge: { const r = tab.ctx.g("cornerRadius") || 0, c = tab.ctx.g("chamferSize") || 0; return c > 0 && r > 0 ? "FILLET" : c > 0 ? "CHAMFER " + c : r >= 99 ? "PILL" : "R" + r }
        CustomizerPicker {
            options: [ { v: "square", t: "SQUARE" }, { v: "soft", t: "SOFT 8" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CHAMFER" }, { v: "fillet", t: "FILLET" } ]
            current: { const r = tab.ctx.g("cornerRadius") || 0, c = tab.ctx.g("chamferSize") || 0
                       return c > 0 && r > 0 ? "fillet" : c > 0 ? "chamfer" : r >= 99 ? "pill" : r > 0 ? "soft" : "square" }
            onChose: v => {
                const m = { square: [0, 0], soft: [8, 0], pill: [999, 0], chamfer: [0, 8], fillet: [6, 8] }[v]
                tab.ctx.setG("cornerRadius", m[0]); tab.ctx.setG("chamferSize", m[1])
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Corner radius"; enabled: (tab.ctx.g("cornerRadius") || 0) < 99; to: 14; step: 1; unit: "px"; displayScale: 1; value: Math.min(14, tab.ctx.g("cornerRadius") || 0); onMoved: v => tab.ctx.setG("cornerRadius", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Chamfer cut"; to: 8; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.g("chamferSize") || 0; onMoved: v => tab.ctx.setG("chamferSize", v) }
        }
        CustomizerCard {
            title: "Advanced"
            open: false
            visible: (tab.ctx.g("chamferSize") || 0) > 0
            CustomizerSlider { Layout.fillWidth: true; label: "Corner angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1; value: tab.ctx.g("chamferAngle") || 45; onMoved: v => tab.ctx.setG("chamferAngle", v) }
        }
    }

    CustomizerCard {
        title: "Shell borders"
        advanced: true
        description: "Set shell-wide outline defaults. For a single bar, use Bar. For the desktop bezel, use Frames → Screen frame."
        badge: (tab.shellStyle.border || "hairline").toUpperCase() + " · " + (tab.shellStyle.borderSize !== undefined ? tab.shellStyle.borderSize : 1) + "PX"
        CustomizerLabel { text: "BORDER STYLE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        // one enum, eight values: four structural forms and four finishes, in one 4×2 block
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            rowSpacing: 3
            columnSpacing: 3
            Repeater {
                model: [ { v: "hairline", t: "HAIRLINE" }, { v: "double-bevel", t: "BEVEL" }, { v: "brackets", t: "BRACKETS" }, { v: "stepped", t: "STEPPED" },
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
            options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" },
                       { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
            current: (ShellState.geometry.global || {}).borderColor || ""
            onChose: v => ShellState.set("geometry", "global.borderColor", v)
        }
        CustomizerSlider { Layout.fillWidth: true; label: "Border size"; enabled: (tab.shellStyle.border || "hairline") !== "none"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1; value: tab.shellStyle.borderSize !== undefined ? tab.shellStyle.borderSize : 1; onMoved: v => ShellState.set("geometry", "global.borderSize", v) }
    }

    CustomizerCard {
        visible: tab.topMetrics.shape === "notch"
        title: "Notches"
        advanced: true
        description: tab.drawsBays ? "Position measures from the left. Width, depth and radius are in pixels." : tab.bezelMode === "tabs" ? "Tabs draws separate bezel projections. Choose Fused or Floating in Frames to use notch bays." : "Select the Notch bar shape and use Floating or Flush edge placement to edit these bays."
        badge: tab.drawsBays ? (tab.ctx.bar().notches || []).length + " BAYS" : ""
        RowLayout {
            visible: tab.drawsBays
            Layout.fillWidth: true
            CustomizerLabel { text: "COUNT"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
            CustomizerChoice { text: "−"; hint: "Remove the last notch"; enabled: (tab.ctx.bar().notches || []).length > 0; Layout.fillWidth: false; implicitWidth: 26
                               onPicked: tab.ctx.setBar("notches", (tab.ctx.bar().notches || []).slice(0, -1)) }
            CustomizerLabel { text: (tab.ctx.bar().notches || []).length; font.pixelSize: Theme.sizeLg; Layout.preferredWidth: 30; horizontalAlignment: Text.AlignHCenter }
            CustomizerChoice { text: "+"; hint: "Add a notch, up to four"; enabled: (tab.ctx.bar().notches || []).length < 4; Layout.fillWidth: false; implicitWidth: 26
                               onPicked: { const n = (tab.ctx.bar().notches || []).slice(); if (n.length < 4) { n.push({ edge: "bottom", pos: [0.5, 0.82, 0.18, 0.66][n.length], width: 260, depth: 24, slope: 24, radius: 0 }); tab.ctx.setBar("notches", n) } } }
        }
        Repeater {
            model: tab.drawsBays ? (tab.ctx.bar().notches || []).length : 0
            Rectangle {
                id: nrow
                required property int index
                readonly property var modelData: (tab.ctx.bar().notches || [])[index] || ({ pos: 0.5, width: 0, depth: 0 })
                function upd(k, v) { const n = ShellState.clone(tab.ctx.bar().notches); n[index][k] = v; if (k === "depth") n[index].slope = v; tab.ctx.setBar("notches", n) }
                Layout.fillWidth: true; implicitHeight: ncol.implicitHeight + 8
                color: "transparent"
                ColumnLayout {
                    id: ncol; x: 6; y: 4; width: parent.width - 12; spacing: 3
                    CustomizerLabel { text:  "Notch " + (nrow.index + 1) + " · " + Math.round(nrow.modelData.pos * 100) + "%  ·  " + nrow.modelData.width + "×" + nrow.modelData.depth + "  r" + (nrow.modelData.radius || 0) }
                    GridLayout {
                        columns: 2; Layout.fillWidth: true; rowSpacing: 5; columnSpacing: 6
                        CustomizerSlider { Layout.fillWidth: true; label: "Position"; from: 0.05; to: 0.95; value: nrow.modelData.pos; onMoved: v => nrow.upd("pos", v) }
                        CustomizerSlider { Layout.fillWidth: true; label: "Width"; unit: "px"; displayScale: 1; from: 80; to: 600; step: 4; value: nrow.modelData.width; onMoved: v => nrow.upd("width", v) }
                        CustomizerSlider { Layout.fillWidth: true; label: "Depth"; unit: "px"; displayScale: 1; from: 8; to: 48; step: 1; value: nrow.modelData.depth; onMoved: v => nrow.upd("depth", v) }
                        CustomizerSlider { Layout.fillWidth: true; label: "Radius"; unit: "px"; displayScale: 1; from: 0; to: 20; step: 1; value: nrow.modelData.radius || 0; onMoved: v => nrow.upd("radius", v) }
                    }
                    NotchBayModules { ctx: tab.ctx; bayIndex: nrow.index; notch: nrow.modelData }
                }
            }
        }
    }
}
