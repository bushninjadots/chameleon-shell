pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WindowEffectsCard — WINDOWS › LOOK: gaps, rounding, border, blur, dim and opacity.
CustomizerCard {
    id: fxCard
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
    title: "Window effects"
    description: "Native Hyprland app windows (Kitty, browsers, editors). Inner gaps separate tiled windows; blur, dimming and speed follow their toggles."
    badge: "HYPRLAND · " + (tab.de.blur_enabled !== false ? "BLUR " : "FLAT ") + (tab.an.enabled !== false ? "ANIM" : "SNAP")

    function appGlassPreset(preset) {
        if (preset === "crystal")
            return { blur_enabled: true, blur_size: 7, blur_passes: 4, blur_vibrancy: 0.30, blur_noise: 0.0, active_opacity: 0.78, inactive_opacity: 0.68 }
        if (preset === "solid")
            return { blur_enabled: true, blur_size: 6, blur_passes: 2, blur_vibrancy: 0.17, blur_noise: 0.01, active_opacity: 1.0, inactive_opacity: 0.94 }
        return { blur_enabled: true, blur_size: 10, blur_passes: 3, blur_vibrancy: 0.22, blur_noise: 0.015, active_opacity: 0.86, inactive_opacity: 0.74 }
    }
    function matchesAppGlass(preset) {
        const p = appGlassPreset(preset)
        const ao = tab.de.active_opacity !== undefined ? Number(tab.de.active_opacity) : 1.0
        const io = tab.de.inactive_opacity !== undefined ? Number(tab.de.inactive_opacity) : 0.94
        const bs = tab.de.blur_size !== undefined ? Number(tab.de.blur_size) : 6
        const bp = tab.de.blur_passes !== undefined ? Number(tab.de.blur_passes) : 2
        return (tab.de.blur_enabled !== false) === p.blur_enabled
            && Math.abs(ao - p.active_opacity) < 0.011
            && Math.abs(io - p.inactive_opacity) < 0.011
            && Math.round(bs) === p.blur_size
            && Math.round(bp) === p.blur_passes
    }
    function applyAppGlass(preset) {
        const p = appGlassPreset(preset)
        const h = ShellState.clone(ShellState.hypr || ShellState.defaultHypr)
        h.decoration = Object.assign({}, h.decoration || {}, p)
        ShellState.hypr = h
        Hypr.blurEnabled = p.blur_enabled
        Hypr.setOptions({
            "decoration:blur:size": p.blur_size,
            "decoration:blur:passes": p.blur_passes,
            "decoration:blur:vibrancy": p.blur_vibrancy,
            "decoration:blur:noise": p.blur_noise,
            "decoration:active_opacity": p.active_opacity,
            "decoration:inactive_opacity": p.inactive_opacity
        })
        Hypr.setHyprOption("decoration.blur_enabled", p.blur_enabled)
    }

    RowLayout {
        Layout.fillWidth: true; spacing: 6
        CustomizerChoice { Layout.fillWidth: true; implicitHeight: 28; text: qsTr("FROSTED GLASS"); active: fxCard.matchesAppGlass("frosted"); hint: qsTr("App windows: 86/74% opacity, 10px 3-pass blur with vibrancy"); onPicked: fxCard.applyAppGlass("frosted") }
        CustomizerChoice { Layout.fillWidth: true; implicitHeight: 28; text: qsTr("CRYSTAL"); active: fxCard.matchesAppGlass("crystal"); hint: qsTr("App windows: 78/68% opacity, crisp 4-pass blur, high vibrancy"); onPicked: fxCard.applyAppGlass("crystal") }
        CustomizerChoice { Layout.fillWidth: true; implicitHeight: 28; text: qsTr("SOLID"); active: fxCard.matchesAppGlass("solid"); hint: qsTr("App windows: opaque active, 94% inactive"); onPicked: fxCard.applyAppGlass("solid") }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 16
        CustomizerSlider { Layout.fillWidth: true; label: "Active opacity"; from: 0.5; to: 1.0; step: 0.02
                           value: tab.de.active_opacity !== undefined ? Number(tab.de.active_opacity) : 1.0
                           onMoved: v => Hypr.setHyprOption("decoration.active_opacity", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Inactive opacity"; from: 0.4; to: 1.0; step: 0.02
                           value: tab.de.inactive_opacity !== undefined ? Number(tab.de.inactive_opacity) : 0.94
                           onMoved: v => Hypr.setHyprOption("decoration.inactive_opacity", v) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 16
        CustomizerSlider { Layout.fillWidth: true; label: "Inner gaps"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                           value: Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top")
                           onMoved: v => Hypr.setHyprOption("decoration.gaps_in", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Outer gaps"; enabled: !Hypr.perimeterManaged; from: 0; to: 48; step: 1; unit: "px"; displayScale: 1
                           value: Hypr.baselineGaps
                           onMoved: v => Hypr.setHyprOption("decoration.gaps_out", v) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 16
        CustomizerSlider { Layout.fillWidth: true; label: "Window rounding"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                           value: Number(Hypr.decorationValue("rounding", 4))
                           onMoved: v => Hypr.setHyprOption("decoration.rounding", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Window border"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1
                           value: Number(Hypr.decorationValue("border_size", 1))
                           onMoved: v => Hypr.setHyprOption("decoration.border_size", v) }
    }
    GridLayout {
        Layout.fillWidth: true; columns: 2; uniformCellWidths: true; rowSpacing: 4; columnSpacing: 16
        TacticalToggle { settingsRow: true; label: "Blur"; checked: tab.de.blur_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.blur_enabled", on) }
        TacticalToggle { settingsRow: true; label: "Blur xray"; enabled: Hypr.blurEnabled; checked: Boolean(tab.de.blur_xray); onToggled: on => Hypr.setHyprOption("decoration.blur_xray", on) }
        TacticalToggle { settingsRow: true; label: "Shadow"; checked: tab.de.shadow_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.shadow_enabled", on) }
        TacticalToggle { settingsRow: true; label: "Dim inactive"; checked: Boolean(tab.de.dim_inactive); onToggled: on => Hypr.setHyprOption("decoration.dim_inactive", on) }
        TacticalToggle { settingsRow: true; label: "Animations"; checked: tab.an.enabled !== false; onToggled: on => Hypr.setHyprOption("animations.enabled", on) }
    }
    RowLayout {
        visible: Hypr.blurEnabled
        Layout.fillWidth: true; spacing: 16
        CustomizerSlider { Layout.fillWidth: true; label: "Blur size"; visible: Hypr.blurEnabled; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1
                           value: tab.de.blur_size !== undefined ? Number(tab.de.blur_size) : 6
                           onMoved: v => Hypr.setHyprOption("decoration.blur_size", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Blur passes"; visible: Hypr.blurEnabled; from: 1; to: 5; step: 1; unit: "x"; displayScale: 1
                           value: tab.de.blur_passes !== undefined ? Number(tab.de.blur_passes) : 2
                           onMoved: v => Hypr.setHyprOption("decoration.blur_passes", v) }
    }
    RowLayout {
        visible: Hypr.blurEnabled
        Layout.fillWidth: true; spacing: 16
        CustomizerSlider { Layout.fillWidth: true; label: "Blur vibrancy"; from: 0; to: 1.0; step: 0.02
                           value: tab.de.blur_vibrancy !== undefined ? Number(tab.de.blur_vibrancy) : 0.17
                           onMoved: v => Hypr.setHyprOption("decoration.blur_vibrancy", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Blur noise"; from: 0; to: 0.1; step: 0.005
                           value: tab.de.blur_noise !== undefined ? Number(tab.de.blur_noise) : 0.01
                           onMoved: v => Hypr.setHyprOption("decoration.blur_noise", v) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        CustomizerLabel { text: "VRR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 32 }
        CustomizerChoice { text: "OFF"; active: Number(tab.h.vrr || 0) === 0; onPicked: Hypr.setHyprOption("vrr", 0) }
        CustomizerChoice { text: "ALWAYS"; active: Number(tab.h.vrr || 0) === 1; onPicked: Hypr.setHyprOption("vrr", 1) }
        CustomizerChoice { text: "FULLSCREEN"; active: Number(tab.h.vrr || 0) === 2; onPicked: Hypr.setHyprOption("vrr", 2) }
    }
    property bool showAdvancedFx: false
    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
    Item {
        Layout.fillWidth: true; height: 22
        RowLayout {
            anchors.fill: parent; spacing: 6
            CustomizerLabel { text: fxCard.showAdvancedFx ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerLabel { text: qsTr("DIM & SPEED"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle dim and speed options"); onClicked: fxCard.showAdvancedFx = !fxCard.showAdvancedFx }
    }
    RowLayout {
        visible: fxCard.showAdvancedFx
        Layout.fillWidth: true; spacing: 16
        CustomizerSlider { Layout.fillWidth: true; label: "Dim strength"; visible: tab.de.dim_inactive === true; from: 0; to: 0.5; step: 0.02
                           value: tab.de.dim_strength !== undefined ? Number(tab.de.dim_strength) : 0.12
                           onMoved: v => Hypr.setHyprOption("decoration.dim_strength", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Animation speed"; visible: tab.an.enabled !== false; from: 0.3; to: 2.0; step: 0.1; unit: "x"; displayScale: 1
                           value: tab.an.speed !== undefined ? Number(tab.an.speed) : 1.0
                           onMoved: v => Hypr.setHyprOption("animations.speed", v) }
    }
}
