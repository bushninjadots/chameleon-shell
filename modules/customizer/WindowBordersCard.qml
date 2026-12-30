pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WindowBordersCard — WINDOWS › BORDERS: the width of Hyprland's border and the angle of its colour.
CustomizerCard {
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
    title: "Window borders"
    searchWords: "angle light width"
    description: "The border Hyprland draws around each window."
    LinesOffNote { part: "windows" }
    CustomizerSlider { Layout.fillWidth: true; label: "Window border thickness"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1
                       value: Number(Hypr.decorationValue("border_size", 1))
                       onMoved: v => Hypr.setHyprOption("decoration.border_size", v) }
    // the gradient turns with the focused window so its lit end faces the screen centre (services/hypr/BorderLight)
    TacticalToggle { settingsRow: true; label: "Bright end of the border faces the screen centre"; enabled: tab.ctx.borderSize > 0 && !["auto", "none"].includes(tab.ctx.activeBorderRole)
                     checked: ((ShellState.geometry || {}).hyprBorder || {}).followLight === true
                     onToggled: on => ShellState.set("geometry", "hyprBorder", Object.assign({}, (ShellState.geometry || {}).hyprBorder || {}, { followLight: on })) }
    CustomizerSlider { Layout.fillWidth: true; label: "Border colour angle"; enabled: tab.ctx.borderSize > 0 && !["auto", "none"].includes(tab.ctx.activeBorderRole) && ((ShellState.geometry || {}).hyprBorder || {}).followLight !== true; from: 0; to: 360; step: 5; unit: "°"; displayScale: 1; value: tab.ctx.borderAngle
                       onMoved: v => tab.ctx.applyHyprBorder("angle", tab.ctx.activeBorderRole, v) }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Colour: THEME › COLOURS & TEXT › Borders & outlines"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
}
