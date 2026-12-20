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

    RowLayout {
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Inner gaps"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                           value: Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top")
                           onMoved: v => Hypr.setHyprOption("decoration.gaps_in", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Outer gaps"; enabled: !Hypr.perimeterManaged; from: 0; to: 48; step: 1; unit: "px"; displayScale: 1
                           value: Hypr.baselineGaps
                           onMoved: v => Hypr.setHyprOption("decoration.gaps_out", v) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Window rounding"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                           value: Number(Hypr.decorationValue("rounding", 4))
                           onMoved: v => Hypr.setHyprOption("decoration.rounding", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Window border"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1
                           value: Number(Hypr.decorationValue("border_size", 1))
                           onMoved: v => Hypr.setHyprOption("decoration.border_size", v) }
    }
    GridLayout {
        Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
        TacticalToggle { settingsRow: true; label: "Blur"; checked: tab.de.blur_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.blur_enabled", on) }
        TacticalToggle { settingsRow: true; label: "Shadow"; checked: tab.de.shadow_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.shadow_enabled", on) }
        TacticalToggle { settingsRow: true; label: "Dim inactive"; checked: Boolean(tab.de.dim_inactive); onToggled: on => Hypr.setHyprOption("decoration.dim_inactive", on) }
        TacticalToggle { settingsRow: true; label: "Animations"; checked: tab.an.enabled !== false; onToggled: on => Hypr.setHyprOption("animations.enabled", on) }
    }
    RowLayout {
        visible: Hypr.blurEnabled
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Blur size"; visible: Hypr.blurEnabled; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1
                           value: tab.de.blur_size !== undefined ? Number(tab.de.blur_size) : 6
                           onMoved: v => Hypr.setHyprOption("decoration.blur_size", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Blur passes"; visible: Hypr.blurEnabled; from: 1; to: 5; step: 1; unit: "x"; displayScale: 1
                           value: tab.de.blur_passes !== undefined ? Number(tab.de.blur_passes) : 2
                           onMoved: v => Hypr.setHyprOption("decoration.blur_passes", v) }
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
            CustomizerLabel { text: qsTr("OPACITY, DIM & SPEED"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle opacity, dim and speed options"); onClicked: fxCard.showAdvancedFx = !fxCard.showAdvancedFx }
    }
    ColumnLayout {
        visible: fxCard.showAdvancedFx
        Layout.fillWidth: true; spacing: 8
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Active opacity"; from: 0.6; to: 1.0; step: 0.02
                               value: tab.de.active_opacity !== undefined ? Number(tab.de.active_opacity) : 1.0
                               onMoved: v => Hypr.setHyprOption("decoration.active_opacity", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Inactive opacity"; from: 0.5; to: 1.0; step: 0.02
                               value: tab.de.inactive_opacity !== undefined ? Number(tab.de.inactive_opacity) : 0.94
                               onMoved: v => Hypr.setHyprOption("decoration.inactive_opacity", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Dim strength"; visible: tab.de.dim_inactive === true; from: 0; to: 0.5; step: 0.02
                               value: tab.de.dim_strength !== undefined ? Number(tab.de.dim_strength) : 0.12
                               onMoved: v => Hypr.setHyprOption("decoration.dim_strength", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Animation speed"; visible: tab.an.enabled !== false; from: 0.3; to: 2.0; step: 0.1; unit: "x"; displayScale: 1
                               value: tab.an.speed !== undefined ? Number(tab.an.speed) : 1.0
                               onMoved: v => Hypr.setHyprOption("animations.speed", v) }
        }
    }
}
