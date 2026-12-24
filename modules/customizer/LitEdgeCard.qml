import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../WindowFocusRules.js" as WFR

// LitEdgeCard — WINDOWS › BORDERS: the lit line along the focused window's edge.
CustomizerCard {
    id: card
    readonly property var cfg: WFR.litEdge(ShellState.geometry)
    function setKey(key, value) { ShellState.set("geometry", "frame.litEdge." + key, value) }

    title: qsTr("Lit window edge")
    description: qsTr("A glowing line under the window you are in. A window that asks for attention gets a striped one.")
    badge: card.cfg.on ? qsTr("ON") : qsTr("OFF")

    TacticalToggle { settingsRow: true; label: qsTr("Lit window edge"); checked: card.cfg.on; settingFile: "geometry"; settingPath: "frame.litEdge.enabled"; onToggled: on => card.setKey("enabled", on) }
    ColumnLayout {
        visible: card.cfg.on
        Layout.fillWidth: true
        spacing: 8
        CustomizerPicker {
            showLabel: true; label: qsTr("Lit edge side"); settingFile: "geometry"; settingPath: "frame.litEdge.edge"
            options: [{ v: "bottom", t: qsTr("BOTTOM") }, { v: "top", t: qsTr("TOP") }, { v: "left", t: qsTr("LEFT") }, { v: "right", t: qsTr("RIGHT") }, { v: "all", t: qsTr("ALL") }]
            current: card.cfg.edges.length > 1 ? "all" : card.cfg.edges[0]
            onChose: v => card.setKey("edge", v)
        }
        CustomizerPicker {
            showLabel: true; label: qsTr("Lit edge colour"); settingFile: "geometry"; settingPath: "frame.litEdge.color"
            options: [{ v: "window", t: qsTr("MATCH FRAME") }, { v: "rim", t: qsTr("WALLPAPER") }, { v: "signal", t: qsTr("ACCENT") }]
            current: card.cfg.color
            onChose: v => card.setKey("color", v)
        }
        TacticalToggle { settingsRow: true; label: qsTr("Move with music"); checked: card.cfg.music; settingFile: "geometry"; settingPath: "frame.litEdge.music"; onToggled: on => card.setKey("music", on) }
        TacticalToggle { settingsRow: true; label: qsTr("Dim edge on other windows"); checked: card.cfg.showUnfocused; settingFile: "geometry"; settingPath: "frame.litEdge.showUnfocused"; onToggled: on => card.setKey("showUnfocused", on) }
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Edge glow"); settingFile: "geometry"; settingPath: "frame.litEdge.glow"; to: 12; step: 1; unit: "px"; displayScale: 1; value: card.cfg.glow; onMoved: v => card.setKey("glow", v) }
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Edge thickness"); settingFile: "geometry"; settingPath: "frame.litEdge.thickness"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: card.cfg.thickness; onMoved: v => card.setKey("thickness", v) }
        CustomizerSlider { Layout.fillWidth: true; label: qsTr("Distance from the corners"); settingFile: "geometry"; settingPath: "frame.litEdge.inset"; to: 64; step: 2; unit: "px"; displayScale: 1; value: card.cfg.inset; onMoved: v => card.setKey("inset", v) }
    }
}
