pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog
import "../../components/CornerShapes.js" as Shapes

// CornerToolbar — compact floating style & corner-radius editor anchored beside Ui.selectedCorner in Edit Mode.
PanelWindow {
    id: cb
    required property var editor
    readonly property var sel: Ui.selectedCorner
    readonly property string cid: sel ? String(sel.cornerId || "tl") : "tl"
    readonly property var styleObj: (ShellState.layout.cornerStyles || {})[cid] || ({})
    // a shape saved by an earlier version shows as the one it became
    readonly property string curStyle: !styleObj.style || styleObj.style === "auto" ? "auto" : Shapes.kindOf(styleObj.style, false)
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
    function editModule(key) {
        const s = sel, r = anchorRect
        Ui.selectedCorner = null
        Ui.selected = { key: key, section: cid, moduleKey: Catalog.keyOf("", cid, key), barId: "corner", x: r.x, w: r.w, y: r.y + r.h, h: r.h, screen: s.screen }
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
        return isRight ? Math.max(12, Math.round(r.x + r.w - implicitWidth)) : Math.min(sw - implicitWidth - 12, Math.round(r.x))
    }
    margins.top: {
        const sh = screen ? screen.height : 1080, r = anchorRect
        if (!r) return 48
        return isBottom ? Math.max(12, Math.round(r.y - implicitHeight - 14)) : Math.min(sh - implicitHeight - 12, Math.round(r.y + r.h + 14))   // off the corner and the bar beside it
    }
    implicitWidth: 400
    implicitHeight: col.implicitHeight + 24
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-corner-toolbar"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: cb.editor.keyOwner === "corner" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: Math.max(0.94, inh("opacity", 0.94))
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        radius: Theme.corner(10)
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: cb.visible
        Keys.onPressed: e => cb.editor.handleKey(e)
        Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 } height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true }   // glass sheen
        PointerInkLayer { anchors.fill: parent; z: 55; active: cb.visible }   // pointer ink wake (layout.pointerInk)
        ColumnLayout {
            id: col
            x: 12; y: 12; width: parent.width - 24; spacing: 6
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                EditorLabel {
                    text: ({ tl: qsTr("Top left corner"), tr: qsTr("Top right corner"), bl: qsTr("Bottom left corner"), br: qsTr("Bottom right corner") })[cb.cid] || ""
                    color: Theme.text; font.pixelSize: Theme.sizeMd
                }
                EditorLabel {
                    text: cb.curStyle === "auto" ? qsTr("Shape follows the bar") : ""
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
                }
                Item { Layout.fillWidth: true }
                EditorChip { text: "↺"; hint: qsTr("Back to the automatic shape"); Layout.fillWidth: false; implicitWidth: 24; onPicked: cb.resetStyle() }
                EditorChip { text: "✕"; hint: qsTr("Close"); Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.selectedCorner = null }
            }
            Flow {        // what sits in this corner: the name opens its settings, ✕ takes it out
                Layout.fillWidth: true; spacing: 4
                EditorLabel { text: cb.mods.length ? qsTr("Modules") : qsTr("Empty corner"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; width: cb.mods.length ? 54 : implicitWidth; height: 24; verticalAlignment: Text.AlignVCenter }
                Repeater {
                    model: cb.mods
                    RowLayout {
                        id: modChip
                        required property var modelData
                        readonly property string label: Catalog.label(String(modelData))
                        spacing: 2
                        EditorChip {
                            text: modChip.label + "  ✎"; Layout.fillWidth: false; implicitWidth: captionWidth + 16
                            hint: qsTr("Change %1").arg(modChip.label)
                            onPicked: cb.editModule(String(modChip.modelData))
                        }
                        EditorChip {
                            text: "✕"; Layout.fillWidth: false; implicitWidth: 24
                            hint: qsTr("Remove %1 from this corner (add it back from + Module)").arg(modChip.label)
                            onPicked: cb.removeModule(String(modChip.modelData))
                        }
                    }
                }
            }
            EditorOptionRow {
                Layout.fillWidth: true
                title: qsTr("Shape")
                choices: [{ v: "auto", t: qsTr("Auto") }, { v: "quarter", t: qsTr("Quarter") }, { v: "bracket", t: qsTr("Bracket") }, { v: "wedge", t: qsTr("Cut") }, { v: "island", t: qsTr("Island") }]
                current: cb.curStyle
                onPicked: v => cb.patchStyle({ style: v })
            }
            EditorOptionRow {
                Layout.fillWidth: true
                title: qsTr("Windows")
                choices: [{ v: "false", t: qsTr("Under the corners") }, { v: "true", t: qsTr("Clear of them") }]
                current: String((ShellState.layout.cornerStyles || {}).room === true)
                onPicked: v => ShellState.set("layout", "cornerStyles.room", v === "true")
            }
        }
    }
}
