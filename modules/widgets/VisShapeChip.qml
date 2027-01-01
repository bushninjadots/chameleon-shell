import QtQuick
import qs.services

// VisShapeChip — a small choice button of the Shape panel (VisShapePanel, VisShapeChoice).
Rectangle {
    id: chip
    property string text: ""
    property bool on: false
    signal hit()
    width: Math.max(44, ctext.implicitWidth + 14); height: 20; radius: Theme.corner(4)
    color: chip.on ? Theme.signal : Theme.surface
    border.width: 1; border.color: cma.activeFocus ? Theme.text : chip.on ? Theme.signal : Theme.outline
    opacity: chip.enabled ? 1 : 0.45
    Text { id: ctext; anchors.centerIn: parent; text: chip.text; color: chip.on ? Theme.base : Theme.textSecondary
           font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: chip.on ? Font.Bold : Font.Normal }
    MouseArea {
        id: cma
        anchors.fill: parent; anchors.margins: -2; cursorShape: Qt.PointingHandCursor; activeFocusOnTab: chip.enabled
        Accessible.role: Accessible.Button; Accessible.name: chip.text; Accessible.checked: chip.on
        Accessible.onPressAction: chip.hit()
        Keys.onSpacePressed: chip.hit(); Keys.onReturnPressed: chip.hit()
        onClicked: chip.hit()
    }
}
