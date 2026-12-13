pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// DecalsFxCard — STYLE › SHAPE Glass card: fill, opacity, refraction, Relay Glass finish, and hazard intensity.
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
                Layout.fillWidth: false; implicitHeight: 24
                text: qsTr("Blur & window effects ›")
                hint: qsTr("Hyprland blur, blur size, shadows and dimming live in WINDOWS › EFFECTS")
                onPicked: root.tab.ctx.jumpTo("windows", "effects")
            }
            CustomizerChoice {
                Layout.fillWidth: false; implicitHeight: 24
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
            // off = theme.glassOptics "bevel": no wallpaper lensing, only the specular bevel (lighter on the GPU)
            TacticalToggle { settingsRow: true; label: "Glass refraction"; enabled: root.tab.ctx.g("prismRim") === true
                             checked: (ShellState.theme || {}).glassOptics !== "bevel"; onToggled: on => ShellState.set("theme", "glassOptics", on ? "refract" : "bevel") }
        }
        CustomizerSlider { visible: Ui.settingsAdvanced; Layout.fillWidth: true; label: "Hazard intensity"; value: root.tab.ctx.g("hazardIntensity") !== undefined ? root.tab.ctx.g("hazardIntensity") : 1; onMoved: v => root.tab.ctx.setG("hazardIntensity", v) }
    }
}
