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
    readonly property var shellStyle: ShellState.geometry.global || ({})
    readonly property var visSample: {
        const out = []
        for (let i = 0; i < 32; i++) {
            const x = i / 31
            out.push(Math.min(1, 0.95 * Math.exp(-x * 5) + 0.45 * Math.exp(-((x - 0.42) * (x - 0.42)) / 0.01)
                               + 0.25 * Math.exp(-((x - 0.75) * (x - 0.75)) / 0.004) + 0.12 * Math.abs(Math.sin(i * 1.7))))
        }
        return out
    }
    CustomizerCard {
        title: "Glass & blur"
        description: "Set shell-wide background defaults. For a single bar, use its Background control in Bar."
        badge: (root.shellStyle.fill || "solid").toUpperCase()
        CustomizerPicker { options: [ { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "gradient", t: "GRADIENT" }, { v: "tinted", t: "TINTED" }, { v: "none", t: "NONE" } ]
                           current: root.shellStyle.fill; onChose: v => ShellState.set("geometry", "global.fill", v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1; value: root.shellStyle.opacity ?? 0.92
                               onMoved: v => v < 0.15 ? root.tab.ctx.risky("Panel opacity below 15%", () => ShellState.set("geometry", "global.opacity", v)) : ShellState.set("geometry", "global.opacity", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Blur size"; enabled: Hypr.blurEnabled; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1; value: (ShellState.hypr.decoration || {}).blur_size ?? 6; onMoved: v => Hypr.setHyprOption("decoration.blur_size", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { settingsRow: true; label: "Hyprland blur"; checked: Hypr.blurEnabled; onToggled: on => Hypr.setBlur(on) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            // prismatic rim + droplet bevel + event glint (master-spec §2.2–2.4); skipped on ruler, frameless and bezel-fused bars
            TacticalToggle { settingsRow: true; label: "Prism glass"; checked: root.tab.ctx.g("prismRim") === true; onToggled: on => root.tab.ctx.setG("prismRim", on) }
            // Cham, the desk pet (bottom-right, behind windows); no auto-revert: it is a decoration
            TacticalToggle { settingsRow: true; label: "Desk pet"; checked: (ShellState.hud.pet || {}).enabled === true; onToggled: on => ShellState.set("hud", "pet.enabled", on) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            // off = theme.glassOptics "bevel": no wallpaper lensing, only the specular bevel (lighter on the GPU)
            TacticalToggle { settingsRow: true; label: "Glass refraction"; enabled: root.tab.ctx.g("prismRim") === true
                             checked: (ShellState.theme || {}).glassOptics !== "bevel"; onToggled: on => ShellState.set("theme", "glassOptics", on ? "refract" : "bevel") }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            // Bar Lab picks (2026-12-10): all off by default except the focus fold
            TacticalToggle { settingsRow: true; label: "Liquid gauges"; checked: root.tab.ctx.g("liquidGauges") === true; onToggled: on => root.tab.ctx.setG("liquidGauges", on) }
            TacticalToggle { settingsRow: true; label: "Day ribbon"; checked: root.tab.ctx.g("dayRibbon") === true; onToggled: on => root.tab.ctx.setG("dayRibbon", on) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { settingsRow: true; label: "Focus folds the bar"; checked: root.tab.ctx.g("focusFold") !== false; onToggled: on => root.tab.ctx.setG("focusFold", on) }
        }
        CustomizerLabel { text: "LABEL DENSITY"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker { options: [ { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
                           current: root.tab.ctx.g("density"); onChose: v => root.tab.ctx.setG("density", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Hazard intensity"; value: root.tab.ctx.g("hazardIntensity") !== undefined ? root.tab.ctx.g("hazardIntensity") : 1; onMoved: v => root.tab.ctx.setG("hazardIntensity", v) }
    }

    CustomizerCard {
        title: "Audio visualiser"
        description: "Spectrum style and colour. Add the visualiser to a bar in BAR › MODULES (or Home quick switches). Bar dots draw inside the bar itself."
        badge: (root.tab.ctx.g("visStyle") || "strands").toUpperCase()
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
                    SpectrumVis { x: 4; y: 4; width: parent.width - 8; height: 20; style: tile.modelData; preview: true; wanted: false; levels: root.visSample }
                    CustomizerLabel { x: 4; y: 27; text: tile.modelData.toUpperCase(); color: tile.on ? Theme.signal : Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.tab.ctx.setG("visStyle", tile.modelData) }
                }
            }
        }
        CustomizerPicker { options: [ { v: "gradient", t: "GRADIENT" }, { v: "accent", t: "ACCENT" }, { v: "mono", t: "MONO" } ]
                           current: root.tab.ctx.g("visColour") || "gradient"; onChose: v => root.tab.ctx.setG("visColour", v) }
        // bar dots: the in-bar variant, folded in here so there is one visualiser card
        DotVisualizerCard { open: false }
    }
}
