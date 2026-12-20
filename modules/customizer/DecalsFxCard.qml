pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// DecalsFxCard — THEME › SHAPE Glass card: fill, opacity, refraction, Relay Glass finish, and hazard intensity.
ColumnLayout {
    id: root
    required property var tab
    Layout.fillWidth: true
    spacing: 16
    readonly property var shellStyle: ShellState.geometry.global || ({})

    CustomizerCard {
        title: "Glass"
        description: "Set shell-wide background defaults. For a single bar, use its Background control in Bar."
        badge: (root.shellStyle.fill || "solid").toUpperCase()
        CustomizerPicker { label: qsTr("Fill"); options: [ { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "gradient", t: "GRADIENT" }, { v: "tinted", t: "TINTED" }, { v: "none", t: "NONE" } ]
                           current: root.shellStyle.fill; onChose: v => ShellState.set("geometry", "global.fill", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1; value: root.shellStyle.opacity ?? 0.92
                           onMoved: v => v < 0.15 ? root.tab.ctx.risky("Panel opacity below 15%", () => ShellState.set("geometry", "global.opacity", v)) : ShellState.set("geometry", "global.opacity", v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerChoice {
                Layout.fillWidth: true; implicitHeight: 24   // two equal buttons; fillWidth false with no width collapsed them onto each other
                text: qsTr("Blur & window effects ›")
                hint: qsTr("Hyprland blur, blur size, shadows and dimming live in WINDOWS › LOOK")
                onPicked: root.tab.ctx.jumpTo("windows", "effects")
            }
            CustomizerChoice {
                Layout.fillWidth: true; implicitHeight: 24   // two equal buttons; fillWidth false with no width collapsed them onto each other
                text: "RELAY GLASS"
                hint: "The Overcast Relay finish: 70 % glass panels, 10 px cut corners, hairline borders"
                onPicked: {
                    root.tab.ctx.setG("fill", "glass"); root.tab.ctx.setG("opacity", 0.7)
                    root.tab.ctx.setG("cornerRadius", 0); root.tab.ctx.setG("chamferSize", 10); root.tab.ctx.setG("chamferAngle", 45)
                    root.tab.ctx.setG("border", "hairline"); root.tab.ctx.setG("borderSize", 1)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { settingsRow: true; label: "Prism glass"; checked: root.tab.ctx.g("prismRim") === true; onToggled: on => root.tab.ctx.setG("prismRim", on) }
        }
        CustomizerLabel { text: qsTr("GLASS OPTICS"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true; wrapMode: Text.Wrap }
        CustomizerFlowPicker {
            label: qsTr("Glass optics")
            options: [{ v: "bevel", t: "BEVEL · edge shine" }, { v: "refract", t: "REFRACT · wallpaper" }, { v: "liquid", t: "LIQUID · live screen refraction" }]
            current: ShellState.theme.glassOptics || "refract"
            onChose: v => ShellState.set("theme", "glassOptics", v)
        }
        CustomizerLabel {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: ShellState.theme.glassOptics === "liquid" && LiveBackdrop.unsupported
                ? LiveBackdrop.statusText
                : qsTr("Applies to Chameleon shell windows, bars, popouts, drawers and widgets. Bevel adds edge shine; Refract bends the wallpaper; Liquid Glass refracts the live screen (rim-only to prevent feedback). Native app windows (Kitty, browsers, etc.) are composited by Hyprland — configure their blur & opacity under WINDOWS › LOOK.")
            color: ShellState.theme.glassOptics === "liquid" && LiveBackdrop.unsupported ? Theme.warning : Theme.textSecondary
        }
        CustomizerLabel { visible: Ui.settingsAdvanced; Layout.fillWidth: true; wrapMode: Text.Wrap; text: qsTr("Controls how strong warning stripes look on alert and fault surfaces.") }
        CustomizerSlider { visible: Ui.settingsAdvanced; Layout.fillWidth: true; label: "Warning stripe strength"; value: root.tab.ctx.g("hazardIntensity") !== undefined ? root.tab.ctx.g("hazardIntensity") : 1; onMoved: v => root.tab.ctx.setG("hazardIntensity", v) }
    }
}
