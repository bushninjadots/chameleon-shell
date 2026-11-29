pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.editor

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
    readonly property var names: ({ workspaces: "WORKSPACES", clock: "CLOCK", net: "NET", volume: "VOLUME", sysstatus: "SYS.STATUS",
                                    cpumem: "CPU / MEM", settings: "SETTINGS", cpumeter: "CPU METER", memmeter: "MEM METER",
                                    audiometer: "AUDIO METER", barcode: "BARCODE", visualizer: "VISUALISER", media: "MEDIA", notifications: "NOTIFICATIONS",
                                    tray: "SYSTEM TRAY", layout: "HYPR LAYOUT", herdr: "HERDR AGENTS", updates: "UPDATES", shot: "SCREENSHOT", record: "RECORD", expander: "EXPANDER" })
    readonly property var allKeys: Object.keys(names).filter(k => k !== "expander")
    function labelOf(k) {
        if (k === "expander") return "EXPANDER"
        if (ShellState.isExpanderKey(k)) return "EXPANDER #" + k.split("_")[1]
        return names[k] || String(k || "").toUpperCase()
    }
    readonly property var bar: ShellState.bar("top")
    readonly property var unused: allKeys.filter(k => ["left", "center", "right"].every(s => (bar[s] || []).indexOf(k) < 0))

    function addModule(k) {
        const r = (bar.right || []).slice(); r.unshift(k)
        ShellState.set("layout", "bars.top.right", r)
        Ui.addOpen = false
    }
    function stash(sel) {
        const arr = (ShellState.bar(sel.barId)[sel.section] || []).filter(k => k !== sel.key)
        ShellState.set("layout", "bars." + sel.barId + "." + sel.section, arr)
        Ui.selected = null
    }
    function moveToSection(sel, toSec) {
        if (!sel || sel.section === toSec) return
        const L = ShellState.clone(ShellState.layout)
        const b = L.bars[sel.barId]
        const src = (b[sel.section] || []).filter(k => k !== sel.key)
        const dst = (b[toSec] || []).slice()
        dst.push(sel.key)
        b[sel.section] = src; b[toSec] = dst
        const oldK = sel.barId + "." + sel.section + "." + sel.key
        const newK = sel.barId + "." + toSec + "." + sel.key
        if (L.moduleOverrides && L.moduleOverrides[oldK]) {
            L.moduleOverrides[newK] = L.moduleOverrides[oldK]
            delete L.moduleOverrides[oldK]
        }
        ShellState.layout = L
        ShellState.scheduleSave("layout")
        Ui.selected = Object.assign({}, sel, { section: toSec, moduleKey: newK })
    }




    // ── dock ───────────────────────────────────────────────────────────────────────────────────────
    PanelWindow {
        visible: Ui.editMode
        screen: root.screenNow
        anchors.bottom: true
        margins.bottom: ShellState.bottomBarReservedHeight + 16
        implicitWidth: 560
        implicitHeight: 56 + (Ui.addOpen ? addList.implicitHeight + 10 : 0)
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-edit"
        WlrLayershell.layer: WlrLayer.Overlay

        AdaptiveContainer {
            barId: "top"
            anchors.fill: parent
            panelOpacity: 0.97
            fillMode: "solid"
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 0; spacing: 0
                Flow {
                    id: addList
                    visible: Ui.addOpen
                    Layout.fillWidth: true; Layout.margins: 6; spacing: 3
                    Rectangle {
                        width: expChipT.implicitWidth + 12; height: 18
                        color: expM.containsMouse ? Theme.signal : Theme.elevated; border.width: 1; border.color: Theme.signal
                        EditorLabel { id: expChipT; anchors.centerIn: parent; text: "+ EXPANDER"; color: expM.containsMouse ? Theme.base : Theme.signal; font.pixelSize: Theme.sizeXs }
                        MouseArea { id: expM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ShellState.addExpander("top", "right"); Ui.addOpen = false } }
                    }
                    Repeater {
                        model: root.unused
                        Rectangle {
                            id: chip
                            required property string modelData
                            width: chipT.implicitWidth + 12; height: 18
                            color: m.containsMouse ? Theme.signal : Theme.base; border.width: 1; border.color: Theme.hairline
                            EditorLabel { id: chipT; anchors.centerIn: parent; text: "+ " + root.labelOf(chip.modelData); color: m.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                            MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.addModule(chip.modelData) }
                        }
                    }
                    EditorLabel { visible: root.unused.length === 0; text: "ALL STANDARD MODULES PLACED"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 26; Layout.leftMargin: 10; Layout.rightMargin: 10; spacing: 4
                    EditorLabel { text: "BAR"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.rightMargin: 2 }
                    Repeater {
                        model: [ { v: "floating", t: "FLOAT" }, { v: "flush", t: "FLUSH" }, { v: "center-flush", t: "C-NOTCH" } ]
                        EditorChip {
                            required property var modelData
                            readonly property string curAttach: root.bar.attach || (root.bar.shape === "full" ? "flush" : "floating")
                            text: modelData.t
                            active: curAttach === modelData.v
                            onPicked: ShellState.set("layout", "bars.top.attach", modelData.v)
                        }
                    }
                    Rectangle { width: 1; height: 14; color: Theme.hairline; Layout.leftMargin: 2; Layout.rightMargin: 2 }
                    EditorChip { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules("top", true) }
                    EditorChip { text: "MERGE ALL"; onPicked: ShellState.splitAllModules("top", false) }
                    EditorChip { text: "SYS.CFG"; active: Ui.settingsOpen; onPicked: { Ui.settingsTab = "modules"; Ui.settingsOpen = !Ui.settingsOpen } }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
                RowLayout {
                    Layout.fillWidth: true; Layout.preferredHeight: 29; Layout.leftMargin: 12; Layout.rightMargin: 12
                    EditorLabel { text: ":: EDIT MODE"; color: Theme.signal; font.pixelSize: Theme.sizeMd }
                    Item { Layout.fillWidth: true }
                    EditorLabel { text: (Ui.addOpen ? "− " : "+ ") + "ADD MODULE"; font.pixelSize: Theme.sizeSm
                            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: Ui.addOpen = !Ui.addOpen } }
                    Item { Layout.fillWidth: true }
                    EditorLabel { text: "DRAG TO MOVE · CLICK TO SPLIT / STYLE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    Item { Layout.preferredWidth: 14 }
                    EditorLabel { text: "DONE"; color: Theme.nominal; font.pixelSize: Theme.sizeSm
                            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: Ui.editMode = false } }
                }
            }
        }
    }

    // ── per-module inspector ───────────────────────────────────────────────────────────────────────
    ModuleInspector { id: insp; editor: root }
}
