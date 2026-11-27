import QtQuick
import qs.services

// Gear button → opens SYS.CFG (RuntimeCustomizer, coming later; for now emits bar.openSettings()).
Module {
    id: root
    implicitWidth: 18; implicitHeight: 18
    Rectangle {
        anchors.fill: parent
        color: mouse.containsMouse ? Theme.elevated : "transparent"
        border.width: 1; border.color: root.accentName ? root.accentColor : Theme.hairline
        BarLabel { anchors.centerIn: parent; text: "⚙"; font.pixelSize: Theme.sizeMd; baseColor: Theme.text }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: if (root.bar) root.bar.settingsRequested() }
    }
}
