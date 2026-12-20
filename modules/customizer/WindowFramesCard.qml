pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WindowFramesCard — WINDOWS › FRAMES: Chameleon's focused and unfocused window frames.
CustomizerCard {
    required property string frameMode   // FramesTab.frameMode
    title: "Window frames"
    description: "These frames are drawn by Chameleon. Linked geometry follows the bezel or top bar."
    badge: frameMode.toUpperCase()
    CustomizerLabel { text: "ACTIVE FRAME MODE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Frame mode")
        options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIR" }, { v: "double-bevel", t: "BEVEL" }, { v: "stepped", t: "STEP" }, { v: "glow", t: "GLOW" } ]
        current: frameMode
        onChose: v => {
            ShellState.set("geometry", "frame.activeFrameMode", v)
            ShellState.set("geometry", "windowFocus.mode", v)
        }
        // activeFrameMode and its legacy windowFocus.mode mirror are one setting
        resetAction: () => {
            ShellState.set("geometry", "frame.activeFrameMode", "hairline")
            ShellState.set("geometry", "windowFocus.mode", "hairline")
        }
    }
    CustomizerLabel { text: "UNFOCUSED WINDOW FRAMES"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Unfocused frame mode")
        options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIRLINE" } ]
        current: { const m = ((ShellState.geometry || {}).frame || {}).unfocusedFrameMode || "none"; return m === "ticks" ? "hairline" : m }
        onChose: v => ShellState.set("geometry", "frame.unfocusedFrameMode", v)
    }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Colour: THEME › COLOURS › Borders & outlines"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    TacticalToggle { settingsRow: true;
        label: "Link frame geometry"
        checked: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry !== false
        onToggled: on => ShellState.set("geometry", "frame.linkFrameGeometry", on)
    }
    RowLayout {
        visible: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry === false
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Frame chamfer"; to: 24; step: 1; unit: "px"; displayScale: 1
                           value: ((ShellState.geometry || {}).frame || {}).frameChamfer !== undefined ? Number(ShellState.geometry.frame.frameChamfer) : 8
                           onMoved: v => ShellState.set("geometry", "frame.frameChamfer", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Frame radius"; to: 24; step: 1; unit: "px"; displayScale: 1
                           value: ((ShellState.geometry || {}).frame || {}).frameRadius !== undefined ? Number(ShellState.geometry.frame.frameRadius) : 0
                           onMoved: v => ShellState.set("geometry", "frame.frameRadius", v) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Padding"; to: 32; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusPadding
                           onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Stroke"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusStroke
                           onMoved: v => { ShellState.set("geometry", "windowFocus.thickness", v); ShellState.set("geometry", "frame.frameStrokeWidth", v) }
                           // both keys carry the stroke: thickness is the live one, frameStrokeWidth the linked default
                           resetAction: () => {
                               ShellState.set("geometry", "windowFocus.thickness", undefined)
                               ShellState.set("geometry", "frame.frameStrokeWidth", 2)
                           } }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        TacticalToggle { settingsRow: true; label: "Nameplate"; checked: ((ShellState.geometry || {}).frame || {}).showFrameTab === true; onToggled: on => ShellState.set("geometry", "frame.showFrameTab", on) }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Nameplate style")
        visible: ((ShellState.geometry || {}).frame || {}).showFrameTab === true   // opt-in, like WindowFocusRules
        options: [ { v: "clipped", t: "CLIPPED" }, { v: "minimal", t: "MINIMAL" }, { v: "pill", t: "PILL" } ]
        current: ((ShellState.geometry || {}).frame || {}).frameTabStyle || "clipped"
        onChose: v => ShellState.set("geometry", "frame.frameTabStyle", v)
    }
}
