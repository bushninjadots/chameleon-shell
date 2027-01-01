pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog

// ModuleTray — the add list inside the bar editor's dock: type to filter, choose which end of the bar a click adds to,
// or drag a module to any place. It stays open, so several can be added in a row.
Column {
    id: tray
    required property var editor         // LiveBarEditor
    readonly property var found: Catalog.searchUnused(ShellState.layout, field.text)
    spacing: 8
    Component.onCompleted: field.forceActiveFocus()

    Item {
        width: parent.width; height: 28
        Rectangle {
            id: box
            width: 250; height: parent.height; radius: Theme.corner(5)
            color: Theme.base
            border.width: 1; border.color: field.activeFocus ? Theme.signal : Theme.outline
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                verticalAlignment: TextInput.AlignVCenter
                clip: true; selectByMouse: true; activeFocusOnTab: true
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font.family: Theme.font; font.pixelSize: Theme.sizeRead
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Find a module to add")
                onAccepted: if (text && tray.found.length) { tray.editor.addModule(tray.found[0]); clear() }
                Keys.onPressed: e => {   // an empty field has nothing of its own to undo or clear: those keys are the editor's
                    if (e.key === Qt.Key_Escape && text) { clear(); e.accepted = true }
                    else if (!text) EditHistory.handleKey(e)
                }
            }
            ChamLabel {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                visible: !field.text
                text: qsTr("Find a module, Enter adds it")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
            }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4
            EditorLabel { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Adds to"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; rightPadding: 4 }
            Repeater {
                model: Catalog.sectionsFor(tray.editor.barId)
                EditorChip {
                    required property string modelData
                    width: captionWidth + 16
                    text: tray.editor.placeName(modelData)
                    active: tray.editor.addSection === modelData
                    onPicked: tray.editor.addTo = modelData
                }
            }
        }
    }
    Flow {
        width: parent.width; spacing: 4
        Repeater {
            model: tray.found
            TrayChip {
                required property string modelData
                editor: tray.editor
                moduleKey: modelData
                onPicked: tray.editor.addModule(moduleKey)
            }
        }
        EditorLabel {
            visible: tray.found.length === 0
            text: field.text ? qsTr("Nothing left to add matches \"%1\"").arg(field.text) : qsTr("Every module is already on a bar")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium; font.letterSpacing: 0
        }
    }
}
