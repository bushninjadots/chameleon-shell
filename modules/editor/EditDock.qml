pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog

// EditDock — the bar editor's dock, bottom centre: which bar it acts on, undo / redo, the bar's edge and islands, what
// to add, and one line saying what works right now. While a placed module is dragged it is also the place to drop it
// to take it off the bar.
PanelWindow {
    id: win
    required property var editor         // LiveBarEditor
    readonly property bool overBin: editor.overDock(Ui.drag)
    readonly property bool removing: Ui.drag !== null && Ui.drag.fromBar !== ""
    visible: Ui.editMode
    screen: win.editor.screenNow
    anchors.bottom: true
    margins.bottom: Math.max(ShellState.bottomBarReservedHeight, ShellState.bezelCutBottom) + 16
    implicitWidth: 660
    implicitHeight: dock.implicitHeight + 24
    exclusionMode: ExclusionMode.Ignore   // from the display's own edges: the bars' reserved strips would move it off dockRectOn()
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-edit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.editor.keyOwner === "dock" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    // a layer window is never told where it is; LiveBarEditor works it out from this
    Binding { target: win.editor; property: "dockSize"; value: ({ w: win.width, h: win.height, bottom: win.margins.bottom }) }

    AdaptiveContainer {
        id: box
        barId: "top"
        anchors.fill: parent
        panelOpacity: Math.max(0.94, inh("opacity", 0.94))
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        shapeOverride: "inherit"
        radius: Theme.corner(10)
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: true
        Keys.onPressed: e => win.editor.handleKey(e)
        Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 } height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true }   // glass sheen
        // global layout.inkBackdrop silk, loaded by URL so no module import can turn circular
        Loader {
            anchors.fill: parent; z: -1
            readonly property bool want: Ui.editMode
            onWantChanged: want ? setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false }) : setSource("")
            Component.onCompleted: if (want) setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false })
            onLoaded: {
                item.showAmbientOrb = false; item.silkOpacity = 0.14; item.useExternalPointer = true
                item.shown = Qt.binding(() => Ui.editMode)
                item.extMousePos = Qt.binding(() => dockInk.pointerPos)
                item.extMouseStrength = Qt.binding(() => dockInk.pointerStrength)
            }
        }
        PointerInkLayer { id: dockInk; anchors.fill: parent; z: 55; active: Ui.editMode }   // pointer ink wake (layout.pointerInk)

        ColumnLayout {
            id: dock
            x: 12; y: 12; width: parent.width - 24
            spacing: 8
            opacity: Ui.drag !== null ? 0.25 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                EditorLabel { text: qsTr("Edit bar"); color: Theme.text; font.pixelSize: Theme.sizeMd; Layout.rightMargin: 4 }
                Repeater {   // the bars that are on: the one lit is the one this dock changes
                    model: win.editor.liveBars
                    EditorChip {
                        required property string modelData
                        Layout.fillWidth: false; implicitWidth: captionWidth + 16
                        text: win.editor.barName(modelData)
                        hint: qsTr("Change the %1 bar").arg(modelData)
                        active: win.editor.barId === modelData
                        onPicked: { Ui.selected = null; Ui.selectedNotch = null; win.editor.pickedBar = modelData }
                    }
                }
                Item { Layout.fillWidth: true }
                EditorHistoryChips {}
                EditorChip { Layout.fillWidth: false; Layout.leftMargin: 2; implicitWidth: captionWidth + 24; text: qsTr("Done"); active: true; onPicked: Ui.editMode = false }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                EditorOptionRow {
                    Layout.preferredWidth: 372
                    title: qsTr("Edge")
                    choices: [{ v: "floating", t: qsTr("Floating"), hint: qsTr("A gap between the bar and the screen edge") },
                              { v: "flush", t: qsTr("Flush edge"), hint: qsTr("The bar touches the screen edge") },
                              { v: "center-flush", t: qsTr("Center notch"), hint: qsTr("Only the centre touches the screen edge") }]
                    current: win.editor.bar.attach || (win.editor.bar.shape === "full" ? "flush" : "floating")
                    onPicked: v => ShellState.set("layout", "bars." + win.editor.barId + ".attach", v)
                }
                EditorOptionRow {
                    Layout.fillWidth: true
                    title: qsTr("Islands")
                    choices: [{ v: "split", t: qsTr("Split all"), hint: qsTr("Every module gets its own island") },
                              { v: "merge", t: qsTr("Merge all"), hint: qsTr("Modules share one island per section") }]
                    current: "-"
                    onPicked: v => ShellState.splitAllModules(win.editor.barId, v === "split")
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                EditorOptionRow {
                    Layout.preferredWidth: 372
                    title: qsTr("Add")
                    choices: [{ v: "module", t: "+ " + qsTr("Module") }, { v: "expander", t: "+ " + qsTr("Group"), hint: qsTr("A folding group that holds other modules") },
                              { v: "notch", t: "+ " + qsTr("Notch"), hint: qsTr("A bay cut into the bar's edge") }]
                    current: Ui.addOpen ? "module" : ""
                    onPicked: v => { if (v === "module") Ui.addOpen = !Ui.addOpen; else if (v === "expander") win.editor.addExpander(); else win.editor.addNotch() }
                }
                EditorOptionRow {
                    Layout.fillWidth: true
                    title: qsTr("More")
                    choices: (win.editor.barId === "top" ? [{ v: "prism", t: qsTr("Prism"), hint: qsTr("The rolling centre island") }] : [])
                        .concat([{ v: "cfg", t: qsTr("All settings"), hint: qsTr("Open Settings at the bar's modules") }])
                    current: Ui.prismEditOpen ? "prism" : Ui.settingsOpen ? "cfg" : ""
                    onPicked: v => {
                        if (v === "prism") { Ui.selected = null; Ui.selectedCorner = null; Ui.prismEditOpen = !Ui.prismEditOpen }
                        else { Ui.settingsTab = "modules"; Ui.settingsOpen = !Ui.settingsOpen }
                    }
                }
            }
            Loader {
                active: Ui.addOpen; visible: active
                Layout.fillWidth: true
                sourceComponent: ModuleTray { editor: win.editor }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline; opacity: 0.6; Accessible.ignored: true }
            EditorLabel {
                Layout.fillWidth: true; elide: Text.ElideRight
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium; font.letterSpacing: 0
                text: EditHistory.note || (Ui.addOpen ? qsTr("Click a module to add it, or drag it to any bar, notch or corner · Esc closes the list")
                    : qsTr("Drag a module to move it, click it to change it · drag a notch's edges to size it · Esc closes"))
            }
        }

        Rectangle {   // while a placed module is in the air: drop it here to take it off the bar
            anchors { fill: parent; margins: 6 }
            visible: win.removing
            radius: Theme.corner(7)
            color: win.overBin ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : "transparent"
            border.width: win.overBin ? 2 : 1
            border.color: win.overBin ? Theme.signal : Theme.textSecondary
            EditorLabel {
                anchors.centerIn: parent
                text: win.removing ? qsTr("Drop here to remove %1").arg(win.editor.labelOf(Ui.drag.key)) : ""
                color: Theme.text; font.pixelSize: Theme.sizeMd
            }
        }
    }
}
