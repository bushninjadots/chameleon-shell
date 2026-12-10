pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "../bar/BarGeometry.js" as BarGeometry

// FrameAttachSection (CHAM-27) — how this module's island sits in the bezel frame (Figma 09 §04).
// Progressive: ATTACH first; TAB EXTRUSION (shape, depth, hover-extend) only when the island is a tab.
// Picking an attach splits the module into its own island, since attach applies per island.
ColumnLayout {
    id: sec
    required property string mk          // module key, e.g. "top.right.net"
    required property string bid
    required property var ov
    spacing: Theme.spaceSm
    visible: ShellState.bezelWidth > 0

    readonly property string barMode: ShellState.frameModeOf(bid)
    readonly property var placement: BarGeometry.resolveAttach(ShellState.bar(bid), bid, barMode, ov,
        ShellState.bezelCfg, ShellState.screenProfile(Ui.selected?.screen?.name || ""))
    readonly property bool isTab: placement.own && placement.effective === "tab"
    readonly property real depth: placement.depth

    component ChipRow: RowLayout {
        id: row
        required property string label
        required property var choices
        required property string current
        signal picked(string v)
        Layout.fillWidth: true
        spacing: Theme.spaceXs
        EditorLabel { text: row.label; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 78 }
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

    EditorLabel {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Bezel placement: " + ({ tab: "tab", float: "floating island", fused: "fused", none: "no separate island" })[sec.placement.effective]
            + (sec.isTab ? " · " + sec.depth + " px" : "")
        color: Theme.textSecondary
    }
    EditorLabel {
        visible: sec.placement.reason.length > 0
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: sec.placement.reason
        color: Theme.textSecondary
    }
    EditorLabel {   // FR-09: overrides that the frame surface hides are explained, not silently ignored
        readonly property string note: BarGeometry.surfaceNote(sec.placement, sec.ov)
        visible: note.length > 0
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: note
        color: Theme.textSecondary
    }
    EditorChip {
        visible: sec.placement.bar.single
        text: "USE ISLANDS"
        onPicked: {
            const path = "bars." + sec.bid + (sec.bid === "bottom" ? ".mode" : ".shape")
            ShellState.set("layout", path, "islands")
        }
    }
    ChipRow {
        visible: !sec.placement.bar.single && sec.placement.bar.active && !sec.placement.bar.ruler
        label: "BEZEL"
        current: sec.placement.requested
        choices: [{ v: "inherit", t: "INHERIT" }, { v: "tab", t: "TAB" }, { v: "float", t: "FLOAT" }]
                 .concat(sec.barMode === "fused" ? [{ v: "fused", t: "FUSED" }] : [])
        onPicked: v => v === "inherit" ? ShellState.setModule(sec.mk, "frameAttach", undefined) : ShellState.setModuleMany(sec.mk, { split: true, frameAttach: v })
    }

    // ── TAB EXTRUSION ──
    ChipRow {
        visible: sec.isTab
        label: "SHAPE"
        current: sec.ov.tabShape || ShellState.bezelCfg.tabShoulder || "chamfer"
        choices: [{ v: "chamfer", t: "CHAMFER" }, { v: "round", t: "ROUND" }, { v: "square", t: "SQUARE" }]
        onPicked: v => ShellState.setModule(sec.mk, "tabShape", v)
    }
    CustomizerSlider {
        visible: sec.isTab
        // tabs never go shallower than the bar
        label: "Tab depth"; from: Math.min(64, Math.max(12, Math.ceil(Number(sec.placement?.bar?.height) || 12))); to: 64
        step: 1; unit: "px"; displayScale: 1
        Layout.fillWidth: true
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
    CustomizerSlider {
        visible: sec.isTab && (sec.ov.tabExtend || "off") !== "off"
        Layout.fillWidth: true; label: "Extended depth"; from: sec.depth + 4; to: 120; step: 2; unit: "px"; displayScale: 1
        value: sec.placement.extendTo
        onMoved: v => ShellState.setModule(sec.mk, "tabExtendTo", v)
    }
}
