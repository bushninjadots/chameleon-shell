pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog

// CornerToolbar — compact floating style & corner-radius editor anchored beside Ui.selectedCorner in Edit Mode.
PanelWindow {
    id: cb
    required property var editor
    readonly property var sel: Ui.selectedCorner
    readonly property string cid: sel ? String(sel.cornerId || "tl") : "tl"
    readonly property var styleObj: (ShellState.layout.cornerStyles || {})[cid] || ({})
    readonly property string curStyle: styleObj.style || "auto"
    readonly property real curRadius: styleObj.radius !== undefined ? Number(styleObj.radius) : -1
    readonly property bool radiusEnabled: curStyle === "auto" || curStyle === "round" || curStyle === "semicircle"
    readonly property bool isRight: cid === "tr" || cid === "br"
    readonly property bool isBottom: cid === "bl" || cid === "br"

    readonly property var anchorRect: {
        if (!sel) return null
        if (sel.w > 0 && sel.h > 0) return { x: sel.x, y: sel.y, w: sel.w, h: sel.h }
        const out = screen ? screen.name : ""
        const cs = (Ui.cornerSizes || {})[out + ":" + cid] || ({ w: 84, h: 54 })
        const sw = screen ? screen.width : 1920, sh = screen ? screen.height : 1080
        const w = Math.max(72, Number(cs.w) || 84), h = Math.max(46, Number(cs.h) || 54)
        return { x: isRight ? (sw - w) : 0, y: isBottom ? (sh - h) : 0, w: w, h: h }
    }

    function patchStyle(patch) {
        if (!sel) return
        const L = ShellState.clone(ShellState.layout)
        const styles = L.cornerStyles || (L.cornerStyles = {})
        styles[cid] = Object.assign({}, styles[cid] || {}, patch)
        ShellState.layout = L
        ShellState.scheduleSave("layout")
    }
    readonly property var mods: (ShellState.layout.corners || {})[cid] || []
    // take a module out of this corner (to the stash, like the inspector's STASH; add it back from + ADD)
    function removeModule(key) {
        ShellState.layout = Catalog.moveModuleAnywhere(ShellState.clone(ShellState.layout), key, null)
        ShellState.scheduleSave("layout")
        if (Ui.selected && Ui.selected.key === key) Ui.selected = null
    }
    function resetStyle() {
        if (!sel) return
        const L = ShellState.clone(ShellState.layout)
        if (L.cornerStyles) delete L.cornerStyles[cid]
        ShellState.layout = L
        ShellState.scheduleSave("layout")
    }

    visible: Ui.editMode && sel !== null && Ui.drag === null
    screen: cb.editor.screenNow
    anchors { top: true; left: true }
    margins.left: {
        const sw = screen ? screen.width : 1920, r = anchorRect
        if (!r) return 16
        return isRight ? Math.max(12, Math.round(r.x - implicitWidth - 14))
                       : Math.min(sw - implicitWidth - 12, Math.round(r.x + r.w + 14))
    }
    margins.top: {
        const sh = screen ? screen.height : 1080, r = anchorRect
        if (!r) return 48
        return isBottom ? Math.max(12, Math.round(r.y + r.h - implicitHeight))
                        : Math.min(sh - implicitHeight - 12, Math.round(Math.max(12, r.y)))
    }
    implicitWidth: Math.max(324, col.implicitWidth + 16)
    implicitHeight: col.implicitHeight + 16
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-corner-toolbar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: inh("opacity", 0.84)
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        radius: 10
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: cb.visible
        Keys.onEscapePressed: Ui.selectedCorner = null
        Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 } height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true }   // glass sheen
        PointerInkLayer { anchors.fill: parent; z: 55; active: cb.visible }   // pointer ink wake (layout.pointerInk)
        ColumnLayout {
            id: col
            anchors.fill: parent; anchors.margins: 8; spacing: 5
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                EditorLabel {
                    text: "CORNER " + cb.cid.toUpperCase()
                    color: Theme.signal; font.pixelSize: Theme.sizeXs
                }
                EditorLabel {
                    text: cb.curStyle.toUpperCase() + (cb.curRadius >= 90 ? " · FULL" : cb.curRadius >= 0 ? (" · " + Math.round(cb.curRadius) + "PX") : "")
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                }
                Item { Layout.fillWidth: true }
                EditorChip { text: "↺"; Layout.fillWidth: false; implicitWidth: 22; onPicked: cb.resetStyle() }
                EditorChip { text: "✕"; Layout.fillWidth: false; implicitWidth: 22; onPicked: Ui.selectedCorner = null }
            }
            RowLayout {   // what sits in this corner: ✕ takes it out
                Layout.fillWidth: true; spacing: 4
                EditorLabel { text: cb.mods.length ? "MODULES" : "EMPTY CORNER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                Repeater {
                    model: cb.mods
                    EditorChip {
                        required property var modelData
                        text: Catalog.label(String(modelData)).toUpperCase() + "  ✕"
                        Layout.fillWidth: false
                        implicitWidth: Math.max(60, text.length * 8 + 12)
                        hint: qsTr("Remove %1 from this corner (add it back from + ADD)").arg(Catalog.label(String(modelData)))
                        onPicked: cb.removeModule(String(modelData))
                    }
                }
                Item { Layout.fillWidth: true }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Repeater {
                    model: [
                        { id: "auto", label: "AUTO" },
                        { id: "chamfer", label: "CHAMFER" },
                        { id: "round", label: "ROUND" },
                        { id: "semicircle", label: "ARC" },
                        { id: "concave", label: "CONCAVE" }
                    ]
                    EditorChip {
                        required property var modelData
                        text: modelData.label
                        active: cb.curStyle === modelData.id
                        onPicked: cb.patchStyle({ style: modelData.id })
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                enabled: cb.radiusEnabled
                opacity: cb.radiusEnabled ? 1 : 0.45
                EditorLabel { text: "RADIUS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                Repeater {
                    model: [
                        { label: "SHARP", val: 0 },
                        { label: "SOFT", val: 14 },
                        { label: "DEEP", val: 28 },
                        { label: "HALF", val: 48 },
                        { label: "FULL", val: 96 }
                    ]
                    EditorChip {
                        required property var modelData
                        text: modelData.label
                        active: Math.round(cb.curRadius) === modelData.val
                        onPicked: cb.patchStyle({ style: cb.curStyle === "auto" ? "semicircle" : cb.curStyle, radius: modelData.val })
                    }
                }
            }
        }
    }
}
