import QtQuick
import qs.services

// Gear button → toggles SYS.CFG (RuntimeCustomizer). Also bound to Super+I.
// The drawn square stays 18px; the hit area reaches 4px past it so the target is 26px.
Module {
    id: root
    implicitWidth: 18; implicitHeight: 18
    Accessible.role: Accessible.Button
    Accessible.name: "Settings (SYS.CFG, Super+I)"
    Accessible.onPressAction: if (root.bar && !Ui.editMode) root.bar.settingsRequested()
    Rectangle {
        anchors.fill: parent
        color: mouse.containsMouse || Ui.settingsOpen ? Theme.elevated : "transparent"
        border.width: 1; border.color: root.accentName ? root.accentColor : (mouse.containsMouse ? Theme.text : Theme.hairline)
        BarLabel { anchors.centerIn: parent; text: "⚙"; font.pixelSize: Theme.sizeMd; baseColor: Theme.text }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent; anchors.margins: -4
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.bar) root.bar.settingsRequested()
    }
}
