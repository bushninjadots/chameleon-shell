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

    HyprGlassCard {}

    CustomizerCard {
        title: "Shell glass"
        searchWords: "prism glass rim optics liquid opacity"
        description: qsTr("The background of the shell's own bars, panels and widgets.")
        badge: (root.shellStyle.fill || "solid").toUpperCase()
        CustomizerPicker { showLabel: true; label: qsTr("Fill"); options: [ { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "gradient", t: "GRADIENT" }, { v: "tinted", t: "TINTED" }, { v: "none", t: "NONE" } ]
                           current: root.shellStyle.fill; onChose: v => ShellState.set("geometry", "global.fill", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1; value: root.shellStyle.opacity ?? 0.92
                           onMoved: v => v < 0.15 ? root.tab.ctx.risky("Panel opacity below 15%", () => ShellState.set("geometry", "global.opacity", v)) : ShellState.set("geometry", "global.opacity", v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerChoice {
                Layout.fillWidth: true; implicitHeight: 28
                text: qsTr("App window blur ›")
                hint: qsTr("Hyprland blur, shadows and opacity for app windows live in WINDOWS › LOOK")
                onPicked: root.tab.ctx.jumpTo("windows", "look")
            }
            CustomizerChoice {
                Layout.fillWidth: true; implicitHeight: 28
                text: "RELAY GLASS"
                hint: "A ready finish: 70% glass, 10 px cut corners, thin borders. You can undo it for 10 seconds"
                onPicked: root.tab.ctx.risky("Relay glass", () => {      // seven values at once: undo with the 10 s toast
                    root.tab.ctx.setG("fill", "glass"); root.tab.ctx.setG("opacity", 0.7)
                    root.tab.ctx.setG("cornerRadius", 0); root.tab.ctx.setG("chamferSize", 10); root.tab.ctx.setG("chamferAngle", 45)
                    root.tab.ctx.setG("border", "hairline"); root.tab.ctx.setG("borderSize", 1)
                })
            }
        }
        TacticalToggle { settingsRow: true; label: "Coloured glass rim on bars"; checked: root.tab.ctx.g("prismRim") === true; onToggled: on => root.tab.ctx.setG("prismRim", on) }
        CustomizerNote {
            visible: root.tab.ctx.g("prismRim") === true && (ShellState.barInFrame("top") || (root.tab.ctx.bar().shape || "") === "frameless")
            text: qsTr("The top bar has no edge of its own right now (frameless, or joined to the screen frame), so the rim does not show on it.")
        }
        CustomizerLabel { text: qsTr("Glass optics"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
        GlassOpticsPicker {
            current: ShellState.theme.glassOptics || "refract"
            onChose: v => ShellState.set("theme", "glassOptics", v)
        }
        CustomizerLabel {
            visible: ShellState.theme.glassOptics === "liquid" && LiveBackdrop.unsupported
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: LiveBackdrop.statusText
            color: Theme.warning
        }
    }

    CustomizerCard {
        title: qsTr("Warning stripes")
        advanced: true
        description: qsTr("How strong the stripes on alerts and faults look.")
        CustomizerSlider { Layout.fillWidth: true; label: "Warning stripe strength"; value: root.tab.ctx.g("hazardIntensity") !== undefined ? root.tab.ctx.g("hazardIntensity") : 1; onMoved: v => root.tab.ctx.setG("hazardIntensity", v) }
    }
}
