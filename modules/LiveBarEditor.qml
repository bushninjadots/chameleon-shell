pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.editor
import "bar/ModuleCatalog.js" as Catalog

// LiveBarEditor — edit mode:
//   • bottom dock: edge attach + SPLIT ALL / MERGE ALL + SYS.CFG shortcut + ADD MODULE + DONE
//   • tabbed per-module inspector under the selected module:
//     always-visible SPLIT / ATTACH (INHERIT | FLOAT | FLUSH | NOTCH) + 1-click quick templates,
//     plus SURFACE / SHAPE / COLORS sub-tabs, section move, STASH, and ↺ reset.
// Drag & drop between Left / Center / Right lives in DynamicBar.
Scope {
    id: root
    readonly property string barId: Ui.selected ? Ui.selected.barId : "top"
    readonly property var screenNow: {
        if (Ui.selected && Ui.selected.screen) return Ui.selected.screen
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property var allKeys: Catalog.keys()
    readonly property var bar: ShellState.bar(root.barId)        // the dock acts on the selected module's bar
    readonly property var unused: allKeys.filter(k => !Catalog.locate(bar, k))

    function labelOf(k) {
        if (k !== "expander" && ShellState.isExpanderKey(k)) return "EXPANDER #" + k.split("_")[1]
        return Catalog.label(k || "")
    }
    function addModule(k) {
        if (Catalog.locate(bar, k)) return
        ShellState.set("layout", "bars." + root.barId + ".right", [k].concat(bar.right || []))
        Ui.addOpen = false
    }
    function stash(sel) {
        ShellState.layout = Catalog.removeFromBay(ShellState.clone(ShellState.layout), sel.barId, sel.key)
        ShellState.scheduleSave("layout")
        Ui.selected = null
    }
    function moveToSection(sel, toSec) {
        if (!sel || sel.section === toSec) return
        ShellState.layout = Catalog.removeFromBay(ShellState.clone(ShellState.layout), sel.barId, sel.key, toSec)
        ShellState.scheduleSave("layout")
        Ui.selected = Object.assign({}, sel, { section: toSec, moduleKey: sel.barId + "." + toSec + "." + sel.key })
    }

    // ── dock ───────────────────────────────────────────────────────────────────────────────────────
    PanelWindow {
        visible: Ui.editMode
        screen: root.screenNow
        anchors.bottom: true
        margins.bottom: ShellState.bottomBarReservedHeight + 16
        implicitWidth: 560
        implicitHeight: dock.implicitHeight + 16
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-edit"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        AdaptiveContainer {
            barId: "top"
            anchors.fill: parent
            panelOpacity: 0.97
            fillMode: "solid"
            shapeOverride: "inherit"
            radius: Math.min(inh("cornerRadius", 8), 8)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            focus: true
            Keys.onEscapePressed: if (Ui.addOpen) Ui.addOpen = false; else Ui.editMode = false
            ColumnLayout {
                id: dock
                anchors.fill: parent; anchors.margins: 8; spacing: 6
                Flow {
                    id: addList
                    visible: Ui.addOpen
                    Layout.fillWidth: true; spacing: 4
                    EditorChip {
                        text: "+ EXPANDER"
                        width: text.length * 7 + 12; height: implicitHeight
                        onPicked: { ShellState.addExpander("top", "right"); Ui.addOpen = false }
                    }
                    Repeater {
                        model: root.unused
                        EditorChip {
                            required property string modelData
                            text: "+ " + root.labelOf(modelData)
                            width: text.length * 7 + 12; height: implicitHeight
                            onPicked: root.addModule(modelData)
                        }
                    }
                    EditorLabel { visible: root.unused.length === 0; text: "ALL STANDARD MODULES PLACED"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; spacing: 4
                    EditorLabel { text: "BAR EDGE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.rightMargin: 2 }
                    Repeater {
                        model: [ { v: "floating", t: "FLOAT" }, { v: "flush", t: "FLUSH" }, { v: "center-flush", t: "C-NOTCH" } ]
                        EditorChip {
                            required property var modelData
                            readonly property string curAttach: root.bar.attach || (root.bar.shape === "full" ? "flush" : "floating")
                            text: modelData.t
                            active: curAttach === modelData.v
                            onPicked: ShellState.set("layout", "bars." + root.barId + ".attach", modelData.v)
                        }
                    }
                    Rectangle { width: 1; height: 14; color: Theme.hairline; Layout.leftMargin: 2; Layout.rightMargin: 2 }
                    EditorChip { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules(root.barId, true) }
                    EditorChip { text: "MERGE ALL"; onPicked: ShellState.splitAllModules(root.barId, false) }
                    EditorChip { text: "SYS.CFG"; active: Ui.settingsOpen; onPicked: { Ui.settingsTab = "modules"; Ui.settingsOpen = !Ui.settingsOpen } }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 22; spacing: 8
                    EditorLabel { text: "EDIT MODE"; color: Theme.text; font.pixelSize: Theme.sizeMd }
                    Item { Layout.fillWidth: true }
                    EditorChip {
                        text: (Ui.addOpen ? "− " : "+ ") + "ADD MODULE"
                        active: Ui.addOpen; Layout.fillWidth: false; implicitWidth: 106
                        onPicked: Ui.addOpen = !Ui.addOpen
                    }
                    EditorLabel { text: "DRAG TO MOVE · CLICK TO STYLE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true; elide: Text.ElideRight }
                    EditorChip { text: "DONE"; Layout.fillWidth: false; implicitWidth: 56; onPicked: Ui.editMode = false }
                }
            }
        }
    }

    // ── per-module inspector ───────────────────────────────────────────────────────────────────────
    ModuleInspector { id: insp; editor: root }
}
