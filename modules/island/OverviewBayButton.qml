import QtQuick
import qs.services
import qs.components

// OverviewBayButton — a small outlined action under the bar overview's cards (New workspace, Full view): hover / focus states,
// Return / Enter / Space and the screen-reader press all fire triggered().
Rectangle {
    id: btn
    required property string label
    required property string a11yName
    signal triggered()
    implicitWidth: lbl.implicitWidth + 16
    implicitHeight: 24
    radius: Math.min(Theme.corner(4), height / 2)
    color: area.containsMouse ? Theme.elevated : "transparent"
    border.width: 1
    border.color: btn.activeFocus ? Theme.signal : Theme.outline
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: btn.a11yName
    Accessible.onPressAction: btn.triggered()
    Keys.onReturnPressed: btn.triggered()
    Keys.onEnterPressed: btn.triggered()
    Keys.onSpacePressed: btn.triggered()
    ChamLabel {
        id: lbl
        anchors.centerIn: parent
        text: btn.label
        font.pixelSize: Theme.sizeRead
        color: area.containsMouse || btn.activeFocus ? Theme.text : Theme.textSecondary
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.triggered() }
}
