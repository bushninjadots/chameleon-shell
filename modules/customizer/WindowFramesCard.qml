pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WindowFramesCard — WINDOWS › BORDERS: Chameleon's focused and unfocused window frames.
CustomizerCard {
    readonly property string frameMode: ShellState.windowFrameMode
    title: "Window frames"
    searchWords: "nameplate link geometry chamfer stroke padding"
    description: "A line the shell draws around your windows, on top of the border Hyprland draws."
    badge: frameMode.toUpperCase()
    LinesOffNote { part: "windows" }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Focused window")
        options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIRLINE" }, { v: "double-bevel", t: "BEVEL" }, { v: "stepped", t: "STEPPED" }, { v: "glow", t: "GLOW" } ]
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
    CustomizerPicker {
        showLabel: true
        label: qsTr("Other windows")
        options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIRLINE" } ]
        current: { const m = ((ShellState.geometry || {}).frame || {}).unfocusedFrameMode || "none"; return m === "ticks" ? "hairline" : m }
        onChose: v => ShellState.set("geometry", "frame.unfocusedFrameMode", v)
    }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Colour: THEME › COLOURS & TEXT › Borders & outlines"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    TacticalToggle { settingsRow: true;
        label: "Same corners as the shell"
        checked: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry !== false
        onToggled: on => ShellState.set("geometry", "frame.linkFrameGeometry", on)
    }
    RowLayout {
        visible: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry === false
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Frame corner cut"; to: 24; step: 1; unit: "px"; displayScale: 1
                           value: ((ShellState.geometry || {}).frame || {}).frameChamfer !== undefined ? Number(ShellState.geometry.frame.frameChamfer) : 8
                           onMoved: v => ShellState.set("geometry", "frame.frameChamfer", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Frame corner rounding"; to: 24; step: 1; unit: "px"; displayScale: 1
                           value: ((ShellState.geometry || {}).frame || {}).frameRadius !== undefined ? Number(ShellState.geometry.frame.frameRadius) : 0
                           onMoved: v => ShellState.set("geometry", "frame.frameRadius", v) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Frame distance"; to: 32; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusPadding
                           onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Frame thickness"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusStroke
                           onMoved: v => { ShellState.set("geometry", "windowFocus.thickness", v); ShellState.set("geometry", "frame.frameStrokeWidth", v) }
                           // both keys carry the stroke: thickness is the live one, frameStrokeWidth the linked default
                           resetAction: () => {
                               ShellState.set("geometry", "windowFocus.thickness", undefined)
                               ShellState.set("geometry", "frame.frameStrokeWidth", 2)
                           } }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        TacticalToggle { settingsRow: true; label: "Window name on the frame"; checked: ((ShellState.geometry || {}).frame || {}).showFrameTab === true; onToggled: on => ShellState.set("geometry", "frame.showFrameTab", on) }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Name style")
        visible: ((ShellState.geometry || {}).frame || {}).showFrameTab === true   // opt-in, like WindowFocusRules
        options: [ { v: "clipped", t: "CLIPPED" }, { v: "minimal", t: "MINIMAL" }, { v: "pill", t: "PILL" } ]
        current: ((ShellState.geometry || {}).frame || {}).frameTabStyle || "clipped"
        onChose: v => ShellState.set("geometry", "frame.frameTabStyle", v)
    }
}
