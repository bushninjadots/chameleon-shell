import QtQuick
import QtQuick.Layouts
import qs.services

// LinesOffNote — at the top of a card about borders, while the shell draws none (layout.shadows.lines): what is chosen below
// is kept, and shows again with the lines.
RowLayout {
    property string text: qsTr("The shell draws no borders now, shadows hold everything. What you choose here shows when the lines are back.")
    visible: ShellState.lineless
    Layout.fillWidth: true
    spacing: 8
    CustomizerNote { text: parent.text }
    CustomizerChoice {
        text: qsTr("BRING THEM BACK"); hint: qsTr("Borders around windows, widgets, bars and panels")
        implicitWidth: Math.max(60, captionWidth + 14); implicitHeight: 24; Layout.fillWidth: false
        onPicked: Shadows.set("lines", true)
    }
}
