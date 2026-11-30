pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: root
    required property var tab
    Layout.fillWidth: true
    spacing: 16
    CustomizerCard {
        title: "Surface and blur"
        description: "Fill and opacity style the shell panels. Blur size applies to Hyprland blur wherever it is enabled."
        badge: (root.tab.ctx.g("fill") || "solid").toUpperCase()
        open: false
        CustomizerPicker { options: [ { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "gradient", t: "GRADIENT" }, { v: "tinted", t: "TINTED" }, { v: "none", t: "NONE" } ]
                           current: root.tab.ctx.g("fill"); onChose: v => root.tab.ctx.setG("fill", v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1; value: root.tab.ctx.g("opacity") ?? 0.92
                               onMoved: v => v < 0.15 ? root.tab.ctx.risky("Panel opacity below 15%", () => root.tab.ctx.setG("opacity", v)) : root.tab.ctx.setG("opacity", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Blur size"; enabled: Hypr.blurEnabled; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1; value: (ShellState.hypr.decoration || {}).blur_size ?? 6; onMoved: v => Hypr.setHyprOption("decoration.blur_size", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { settingsRow: true; label: "Hyprland blur"; checked: Hypr.blurEnabled; onToggled: on => Hypr.setBlur(on) }
            TacticalToggle { settingsRow: true; label: "Decals"; checked: root.tab.ctx.g("decals") === true; onToggled: on => root.tab.ctx.setG("decals", on) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            // prismatic rim + droplet bevel + event glint (master-spec §2.2–2.4); skipped on ruler, frameless and bezel-fused bars
            TacticalToggle { settingsRow: true; label: "Prism glass"; checked: root.tab.ctx.g("prismRim") === true; onToggled: on => root.tab.ctx.setG("prismRim", on) }
            // Cham, the desk pet (bottom-right, behind windows); no auto-revert: it is a decoration
            TacticalToggle { settingsRow: true; label: "Desk pet"; checked: (ShellState.hud.pet || {}).enabled === true; onToggled: on => ShellState.set("hud", "pet.enabled", on) }
        }
        CustomizerPicker { options: [ { v: "off", t: "HUD OFF" }, { v: "edges", t: "DECALS" }, { v: "max", t: "MAX HUD" } ]
                           current: root.tab.ctx.g("hud") === "max" ? "max" : root.tab.ctx.g("decals") === true ? "edges" : "off"
                           onChose: v => { root.tab.ctx.setG("decals", v !== "off"); root.tab.ctx.setG("hud", v === "max" ? "max" : "off") } }
        CustomizerPicker { options: [ { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
                           current: root.tab.ctx.g("density"); onChose: v => root.tab.ctx.setG("density", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Hazard intensity"; value: root.tab.ctx.g("hazardIntensity") !== undefined ? root.tab.ctx.g("hazardIntensity") : 1; onMoved: v => root.tab.ctx.setG("hazardIntensity", v) }
    }

    CustomizerCard {
        title: "Desktop decals"
        description: "Enable Decals above to show the grid, crosshairs, ruler, and selected corner stamps."
        badge: ((ShellState.decals || {}).stampStyle || "code128").toUpperCase()
        open: false
        GridLayout {
            Layout.fillWidth: true; columns: 4; rowSpacing: 3; columnSpacing: 3
            Repeater {
                model: [ { k: "showGrid", t: "GRID" }, { k: "showCrosshairs", t: "CROSS" }, { k: "showRuler", t: "RULER" }, { k: "showTopLeft", t: "TL" },
                         { k: "showTopRight", t: "TR" }, { k: "showBottomLeft", t: "BL" }, { k: "showBottomRight", t: "BR" } ]
                CustomizerChoice {
                    required property var modelData; text: modelData.t
                    active: (ShellState.decals || {})[modelData.k] !== false
                    onPicked: ShellState.set("decals", modelData.k, !active)
                }
            }
        }
        CustomizerPicker {
            options: [ { v: "code128", t: "BARCODE" }, { v: "datamatrix", t: "MATRIX" }, { v: "serial-tag", t: "SERIAL" }, { v: "reticle", t: "RETICLE" }, { v: "custom-text", t: "TEXT" } ]
            current: (ShellState.decals || {}).stampStyle || "code128"
            onChose: v => ShellState.set("decals", "stampStyle", v)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerLabel { text: "LABEL"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 20
                color: Theme.base; border.width: 1; border.color: stampInput.activeFocus ? Theme.signal : Theme.hairline
                TextInput {
                    id: stampInput; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
                    text: (ShellState.decals || {}).customLabel || ""
                    color: Theme.text; selectionColor: Theme.signal; clip: true
                    font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    onTextEdited: ShellState.set("decals", "customLabel", text)
                }
            }
        }
        CustomizerSlider { Layout.fillWidth: true; label: "Decal scale"; from: 0.7; to: 1.4; step: 0.05; unit: "x"; displayScale: 1
                           value: (ShellState.decals || {}).scale || 1.0; onMoved: v => ShellState.set("decals", "scale", v) }
    }

    CustomizerCard {
        title: "Audio visualizer"
        description: "Select a spectrum style and colour. Enable the visualiser below to put it on the top bar."
        badge: (root.tab.ctx.g("visStyle") || "strands").toUpperCase()
        open: false
        GridLayout {
            Layout.fillWidth: true; columns: 4; rowSpacing: 4; columnSpacing: 4
            Repeater {
                model: ["waves", "bars", "mirror", "strands", "led", "spikes", "dots", "scope"]
                Rectangle {
                    id: tile; required property string modelData
                    readonly property bool on: (root.tab.ctx.g("visStyle") || "strands") === modelData
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: tile.modelData
                    Accessible.onPressAction: root.tab.ctx.setG("visStyle", tile.modelData)
                    Keys.onSpacePressed: root.tab.ctx.setG("visStyle", tile.modelData)
                    Keys.onReturnPressed: root.tab.ctx.setG("visStyle", tile.modelData)
                    Layout.fillWidth: true; implicitHeight: 40; color: Theme.base
                    border.width: 1; border.color: activeFocus ? Theme.text : on ? Theme.signal : (tm.containsMouse ? Theme.textSecondary : Theme.hairline)
                    SpectrumVis { x: 4; y: 4; width: parent.width - 8; height: 20; style: tile.modelData; preview: true; wanted: false; levels: root.tab.visSample }
                    CustomizerLabel { x: 4; y: 27; text: tile.modelData.toUpperCase(); color: tile.on ? Theme.signal : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.tab.ctx.setG("visStyle", tile.modelData) }
                }
            }
        }
        CustomizerPicker { options: [ { v: "gradient", t: "GRADIENT" }, { v: "accent", t: "ACCENT" }, { v: "mono", t: "MONO" } ]
                           current: root.tab.ctx.g("visColour") || "gradient"; onChose: v => root.tab.ctx.setG("visColour", v) }
        RowLayout {
            Layout.fillWidth: true
            TacticalToggle { settingsRow: true;
                label: "Visualiser on top bar"
                checked: ["left", "center", "right"].some(sec => (root.tab.ctx.bar()[sec] || []).indexOf("visualizer") !== -1)
                onToggled: on => {
                    for (const sec of ["left", "center", "right"]) {
                        const arr = (root.tab.ctx.bar()[sec] || []).filter(k => k !== "visualizer")
                        if (on && sec === "center") arr.push("visualizer")
                        root.tab.ctx.setBar(sec, arr)
                    }
                }
            }
        }
    }
}
