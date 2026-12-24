pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// HyprGlassCard — real compositor Liquid Glass (hyprnux/hyprglass C++ plugin) across all apps & layer surfaces.
CustomizerCard {
    id: card
    readonly property var hg: (ShellState.hypr && ShellState.hypr.hyprglass) || ({
        enabled: true, preset: "glass", blurStrength: 2.0, blurIterations: 3,
        refractionStrength: 1.2, chromaticAberration: 0.65, specularStrength: 0.85,
        glassOpacity: 0.92, noiseStrength: 0.0, layers: true
    })
    function setOpt(key, val) { Hypr.setHyprOption("hyprglass." + key, val) }

    title: qsTr("Liquid glass for apps")
    badge: card.hg.enabled ? (card.glassPresets.find(p => p.v === (card.hg.preset || "glass")) || { t: "ON" }).t : qsTr("OFF")
    searchWords: "hyprglass refraction chromatic specular noise"
    description: qsTr("Real glass on your app windows: it bends, blurs and tints what is behind them. Drawn by the hyprglass plugin inside Hyprland. The shell's own bars and panels have their own glass in THEME › CORNERS & GLASS.")
    readonly property var glassPresets: [
        { v: "default", t: "DEFAULT" },
        { v: "clear", t: "CLEAR" },
        { v: "subtle", t: "SUBTLE" },
        { v: "high_contrast", t: "HIGH CONTRAST" },
        { v: "glass", t: "GLASS BLOCK" }
    ]

    PluginNote { plugin: "hyprglass"; paths: [Quickshell.env("HOME") + "/.local/lib/hyprland/plugins/hyprglass.so"] }

    GridLayout {
        Layout.fillWidth: true; columns: 2; uniformCellWidths: true; rowSpacing: 4; columnSpacing: 8
        TacticalToggle { settingsRow: true; label: qsTr("Liquid glass on apps"); checked: card.hg.enabled === true; onToggled: on => card.setOpt("enabled", on) }
        TacticalToggle { settingsRow: true; label: qsTr("Also on bars and panels"); enabled: card.hg.enabled === true; checked: card.hg.layers !== false; onToggled: on => card.setOpt("layers", on) }
    }
    CustomizerFlowPicker {
        enabled: card.hg.enabled === true
        showLabel: true
        label: qsTr("Glass preset")
        options: card.glassPresets
        current: card.hg.preset || "glass"
        onChose: v => card.setOpt("preset", v)
    }
    CustomizerMore {
        text: qsTr("Fine-tune the glass")
        enabled: card.hg.enabled === true
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Refraction"); from: 0; to: 4.0; step: 0.05
                               value: Number(card.hg.refractionStrength ?? 1.2); onMoved: v => card.setOpt("refractionStrength", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Colour fringe"); from: 0; to: 1.5; step: 0.05
                               value: Number(card.hg.chromaticAberration ?? 0.65); onMoved: v => card.setOpt("chromaticAberration", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Glass blur strength"); from: 0; to: 4.0; step: 0.1
                               value: Number(card.hg.blurStrength ?? 2.0); onMoved: v => card.setOpt("blurStrength", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Glass opacity"); from: 0.2; to: 1.0; step: 0.02
                               value: Number(card.hg.glassOpacity ?? 0.92); onMoved: v => card.setOpt("glassOpacity", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Shine"); from: 0; to: 1.5; step: 0.05
                               value: Number(card.hg.specularStrength ?? 0.85); onMoved: v => card.setOpt("specularStrength", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Frosted grain"); from: 0; to: 0.4; step: 0.01
                               value: Number(card.hg.noiseStrength ?? 0.0); onMoved: v => card.setOpt("noiseStrength", v) }
        }
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Glass blur passes"); from: 1; to: 5; step: 1; unit: "x"; displayScale: 1
                           value: Math.round(Number(card.hg.blurIterations ?? 3)); onMoved: v => card.setOpt("blurIterations", Math.round(v)) }
    }
}
