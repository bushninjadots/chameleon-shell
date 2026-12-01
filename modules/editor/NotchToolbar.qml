pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "./PerimeterDrag.js" as PDrag

// NotchToolbar — compact floating action bar anchored beside Ui.selectedNotch for curve, fillet, duplicate & delete.
PanelWindow {
    id: tb
    required property var editor
    readonly property var sel: Ui.selectedNotch
    readonly property var barCfg: sel ? ShellState.bar(sel.barId) : ({})
    readonly property var notch: (sel && Array.isArray(barCfg.notches)) ? barCfg.notches[sel.index] : null
    readonly property bool isConcave: Boolean(notch && notch.curve === "concave")
    readonly property real curRadius: notch ? (Number(notch.radius) || 0) : 0

    function patchNotch(patch) {
        if (!sel) return
        const L = ShellState.clone(ShellState.layout)
        const base = notch || {}
        const merged = Object.assign({ pos: 0.5, width: 260, depth: 14, slope: 16, radius: 0, curve: "" }, base, patch)
        const res = PDrag.applyNotchEdit(L, sel.barId, sel.index, merged, sel.barId)
        ShellState.layout = res.layout
        ShellState.scheduleSave("layout")
    }
    function duplicateNotch() {
        if (!sel || !notch) return
        const L = ShellState.clone(ShellState.layout)
        const b = L.bars[sel.barId]
        const copy = Object.assign({}, notch, { pos: Math.min(0.85, (Number(notch.pos) || 0.5) + 0.22) })
        b.notches = (b.notches || []).concat([copy])
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selectedNotch = Object.assign({}, sel, { index: b.notches.length - 1 })
    }
    function removeNotch() {
        if (!sel) return
        const L = PDrag.deleteNotchFromBar(ShellState.clone(ShellState.layout), sel.barId, sel.index)
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selectedNotch = null
    }

    visible: Ui.editMode && sel !== null && notch !== null && Ui.notchDrag === null
    screen: tb.editor.screenNow
    anchors { top: true; left: true }
    margins.left: sel ? Math.max(12, Math.min((screen ? screen.width : 1920) - implicitWidth - 12, (sel.x || 400) + (sel.w || 200) / 2 - implicitWidth / 2)) : 12
    margins.top: sel ? (sel.barId === "bottom"
        ? Math.max(12, (sel.y || 900) - implicitHeight - 16)
        : Math.min((screen ? screen.height : 1080) - implicitHeight - 16, (sel.y || 36) + (sel.h || 20) + 18)) : 48
    implicitWidth: Math.max(336, row.implicitWidth + 16)
    implicitHeight: 58
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-notch-toolbar"
    WlrLayershell.layer: WlrLayer.Overlay

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: 0.97
        fillMode: "solid"
        radius: 6
        chamfer: 0
        ColumnLayout {
            id: row
            anchors.fill: parent; anchors.margins: 8; spacing: 5
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                EditorLabel {
                    text: tb.sel ? ("NOTCH #" + (tb.sel.index + 1) + " · " + tb.sel.barId.toUpperCase()) : "NOTCH"
                    color: Theme.signal; font.pixelSize: Theme.sizeXs
                }
                EditorLabel {
                    text: tb.notch ? ("W" + Math.round(tb.notch.width || 0) + " × D" + Math.round(tb.notch.depth || 0) + " · S" + Math.round(tb.notch.slope ?? tb.notch.depth ?? 0)) : ""
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                }
                Item { Layout.fillWidth: true }
                EditorChip { text: "✕"; Layout.fillWidth: false; implicitWidth: 22; onPicked: Ui.selectedNotch = null }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                EditorChip { text: "ANGLED"; active: !tb.isConcave; onPicked: tb.patchNotch({ curve: "" }) }
                EditorChip { text: "CONCAVE"; active: tb.isConcave; onPicked: tb.patchNotch({ curve: "concave" }) }
                Repeater {
                    model: [0, 8, 14]
                    EditorChip {
                        required property int modelData
                        text: "R" + modelData
                        active: Math.round(tb.curRadius) === modelData
                        onPicked: tb.patchNotch({ radius: modelData })
                    }
                }
                EditorChip { text: "CENTER"; onPicked: tb.patchNotch({ pos: 0.5 }) }
                EditorChip { text: "DUP"; onPicked: tb.duplicateNotch() }
                EditorChip { text: "DEL"; onPicked: tb.removeNotch() }
            }
        }
    }
}
