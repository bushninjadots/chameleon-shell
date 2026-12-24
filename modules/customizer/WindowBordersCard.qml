pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WindowBordersCard — WINDOWS › LOOK: corner power and the lit border angle.
CustomizerCard {
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
    title: "Window borders"
    advanced: true
    searchWords: "corner power angle light"
    description: "The border Hyprland draws around each window. Its width is in Window effects."
    open: false
    CustomizerSlider { Layout.fillWidth: true; label: "Corner smoothness"; enabled: tab.ctx.rounding > 0; from: 1.5; to: 6.0; step: 0.5; unit: ""; displayScale: 1; value: tab.ctx.roundingPower
                       onMoved: v => Hypr.setHyprOption("decoration.rounding_power", v) }
    // the gradient turns with the focused window so its lit end faces the screen centre (services/hypr/BorderLight)
    TacticalToggle { settingsRow: true; label: "Bright end of the border faces the screen centre"; enabled: tab.ctx.borderSize > 0 && !["auto", "none"].includes(tab.ctx.activeBorderRole)
                     checked: ((ShellState.geometry || {}).hyprBorder || {}).followLight === true
                     onToggled: on => ShellState.set("geometry", "hyprBorder", Object.assign({}, (ShellState.geometry || {}).hyprBorder || {}, { followLight: on })) }
    CustomizerSlider { Layout.fillWidth: true; label: "Border colour angle"; enabled: tab.ctx.borderSize > 0 && !["auto", "none"].includes(tab.ctx.activeBorderRole) && ((ShellState.geometry || {}).hyprBorder || {}).followLight !== true; from: 0; to: 360; step: 5; unit: "°"; displayScale: 1; value: tab.ctx.borderAngle
                       onMoved: v => tab.ctx.applyHyprBorder("angle", tab.ctx.activeBorderRole, v) }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Colour: THEME › COLOURS › Borders & outlines"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
}
