pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/BarGeometry.js" as BarGeometry

// FrameAttachSection (CHAM-27) — how this module's island sits in the bezel frame (Figma 09 §04).
// Progressive: ATTACH first; TAB EXTRUSION (shape, depth, hover-extend) only when the island is a tab.
// Picking an attach splits the module into its own island, since attach applies per island.
ColumnLayout {
    id: sec
    required property string mk          // module key, e.g. "top.right.net"
    required property string bid
    required property var ov
    spacing: 6
    visible: ShellState.bezelWidth > 0

    readonly property string barMode: ShellState.frameModeOf(bid)
    readonly property string attach: ov.frameAttach || "inherit"
    readonly property string effective: BarGeometry.islandAttach(barMode, ov.split ? ov : {})
    readonly property bool isTab: effective === "tab"
    readonly property real baseDepth: BarGeometry.tabBaseDepth(ShellState.bar(bid), bid === "bottom", ShellState.bezelCfg)
    readonly property real depth: BarGeometry.numberOr(ov.tabDepth, baseDepth)

    component ChipRow: RowLayout {
        id: row
        required property string label
        required property var choices
        required property string current
        signal picked(string v)
        Layout.fillWidth: true
        spacing: 4
        EditorLabel { text: row.label; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 78 }
        Repeater {
            model: row.choices
            EditorChip {
                required property var modelData
                text: modelData.t
                active: row.current === modelData.v
                onPicked: row.picked(modelData.v)
            }
        }
    }

    EditorLabel { text: "IN THE FRAME // BAR " + sec.barMode.toUpperCase(); color: Theme.muted; font.pixelSize: Theme.sizeXs }
    ChipRow {
        label: "ATTACH"
        current: sec.attach
        choices: [{ v: "inherit", t: "INHERIT" }, { v: "tab", t: "TAB" }, { v: "float", t: "FLOAT" }]
                 .concat(sec.barMode === "fused" ? [{ v: "fused", t: "FUSED" }] : [])
        onPicked: v => ShellState.setModuleMany(sec.mk, { split: true, frameAttach: v === "inherit" ? undefined : v })
    }

    // ── TAB EXTRUSION ──
    ChipRow {
        visible: sec.isTab
        label: "SHAPE"
        current: sec.ov.tabShape || ShellState.bezelCfg.tabShoulder || "chamfer"
        choices: [{ v: "chamfer", t: "CHAMFER" }, { v: "round", t: "ROUND" }, { v: "square", t: "SQUARE" }]
        onPicked: v => ShellState.setModule(sec.mk, "tabShape", v)
    }
    ParametricSlider {
        visible: sec.isTab
        Layout.fillWidth: true; label: "DEPTH"; from: 12; to: 64; step: 1; unit: "px"; displayScale: 1
        value: sec.depth
        onMoved: v => ShellState.setModule(sec.mk, "tabDepth", v)
    }
    ChipRow {
        visible: sec.isTab
        label: "HOVER EXTEND"
        current: sec.ov.tabExtend || "off"
        choices: [{ v: "off", t: "OFF" }, { v: "hover", t: "HOVER" }, { v: "event", t: "EVENT" }]
        onPicked: v => ShellState.setModule(sec.mk, "tabExtend", v === "off" ? undefined : v)
    }
    ParametricSlider {
        visible: sec.isTab && (sec.ov.tabExtend || "off") !== "off"
        Layout.fillWidth: true; label: "EXTEND TO"; from: sec.depth + 4; to: 120; step: 2; unit: "px"; displayScale: 1
        value: BarGeometry.numberOr(sec.ov.tabExtendTo, sec.depth + 22)
        onMoved: v => ShellState.setModule(sec.mk, "tabExtendTo", v)
    }
}
