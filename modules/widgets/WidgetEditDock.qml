pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.editor
import "../../services/widgets/WidgetLayoutMath.js" as WM
import "../../components/PlainWords.js" as Plain

// WidgetEditDock — the widget editor's dock, bottom centre of each display (or top centre, see atTop): add a widget,
// start from a ready layout, undo / redo, done, and one line saying what the keys do right now.
AdaptiveContainer {
    id: dockBox
    required property string outputName
    required property var bounds
    required property var items
    property bool dragging: false        // a widget is being dragged: step back so it can go underneath
    readonly property var picked: items.find(w => w && WidgetLayoutService.isSelected(outputName, w.id)) || null
    readonly property bool coding: WidgetLayoutService.codingProfileActive
    width: 640
    height: dock.implicitHeight + 24
    barId: "top"
    radius: Theme.corner(10)
    chamfer: Math.min(inh("chamferSize", 0), 8)
    fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
    panelOpacity: Math.max(0.94, inh("opacity", 0.94))
    borderMode: "hairline"
    opacity: dragging ? 0.2 : 1
    enabled: !dragging
    // at the bottom, or at the top when widgets would sit under it there; it never jumps during a drag
    property bool atTop: false
    readonly property bool wantTop: WM.dockAtTop(items, picked ? picked.id : "", width, height + 8, bounds)
    function settle() { if (!dragging) atTop = wantTop }
    onWantTopChanged: settle()
    onDraggingChanged: settle()
    x: Math.round((parent.width - width) / 2)
    y: atTop ? bounds.y : parent.height - height - 28
    Behavior on y { NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: w => { w.accepted = true } }   // presses stay on the dock

    ColumnLayout {
        id: dock
        x: 12; y: 12; width: parent.width - 24
        spacing: 8
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            EditorLabel { text: qsTr("Edit widgets"); color: Theme.text; font.pixelSize: Theme.sizeMd }
            EditorLabel {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: dockBox.outputName + (dockBox.coding ? " · " + qsTr("Coding profile") : "")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
            EditorHistoryChips {}
            EditorChip { Layout.fillWidth: false; implicitWidth: captionWidth + 24; text: qsTr("Done"); active: true; onPicked: WidgetLayoutService.editMode = false }
        }
        EditorOptionRow {
            Layout.fillWidth: true
            title: qsTr("Add")
            choices: Object.keys(WidgetLayoutService.catalog).map(k => ({ v: k, t: "+ " + Plain.say(WidgetLayoutService.catalog[k].label.toUpperCase()) }))
            onPicked: v => WidgetLayoutService.add(dockBox.outputName, v, dockBox.bounds)
        }
        EditorOptionRow {
            Layout.fillWidth: true
            title: qsTr("Start")
            choices: WidgetLayoutService.presets.map(p => ({ v: p, t: Plain.say(p.toUpperCase()), hint: qsTr("Replace the widgets on this display with the %1 layout").arg(p) }))
                .concat([{ v: "", t: dockBox.coding ? qsTr("Reset") : qsTr("Clear"), hint: qsTr("Remove every widget from this display") }])
            current: "-"
            onPicked: v => { if (v) WidgetLayoutService.applyPreset(dockBox.outputName, v, dockBox.bounds); else WidgetLayoutService.clear(dockBox.outputName) }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline; opacity: 0.6; Accessible.ignored: true }
        EditorLabel {
            Layout.fillWidth: true; elide: Text.ElideRight
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium; font.letterSpacing: 0
            text: EditHistory.note || (!dockBox.items.length ? qsTr("No widgets here yet. Add one, or start from a layout.")
                : dockBox.picked ? qsTr("Arrows move · Alt+arrows resize · Shift for 1 px · Ctrl+D copy · Delete remove · Esc deselect")
                : qsTr("Drag to move · Drop at an edge to join the screen frame · Tab picks the next · Esc closes"))
        }
    }
}
