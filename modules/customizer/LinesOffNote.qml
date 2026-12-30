import QtQuick
import QtQuick.Layouts
import qs.services

// LinesOffNote — at the top of a card about borders, while that part of the desktop has none (Shadows.lined): what is chosen below
// is kept, and shows again with the lines.
RowLayout {
    id: note
    property string part: ""        // "bar", "windows", "widgets" or "panels"; "" is all of them
    property string text: qsTr("There are no borders here now, shadows hold everything. What you choose here shows when the lines are back.")
    visible: part ? !Shadows.lined[part] : !Object.values(Shadows.lined).some(on => on)
    Layout.fillWidth: true
    spacing: 8
    CustomizerNote { text: note.text }
    CustomizerChoice {
        text: qsTr("BRING THEM BACK"); hint: note.part ? qsTr("Only here. For the other parts: Desktop style") : qsTr("Borders around windows, widgets, bars and panels")
        implicitWidth: Math.max(60, captionWidth + 14); implicitHeight: 24; Layout.fillWidth: false
        onPicked: Shadows.setLines(note.part, true)
    }
}
