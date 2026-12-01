import QtQuick
import qs.services
import qs.components

// Gear button → toggles SYS.CFG (RuntimeCustomizer). Also bound to Super+I.
// The drawn well sits 24×24 matching sibling modules; the hit area reaches 4px past it.
Module {
    id: root
    implicitWidth: 24; implicitHeight: 24
    Accessible.role: Accessible.Button
    Accessible.name: "Settings (SYS.CFG, Super+I)"
    Accessible.onPressAction: if (root.bar && !Ui.editMode) root.bar.settingsRequested()
    Rectangle {
        anchors.fill: parent
        radius: root.wellRadius
        color: mouse.containsMouse || Ui.settingsOpen ? Theme.elevated : Theme.surface
        border.width: 1; border.color: root.accentName ? root.accentColor : (mouse.containsMouse || Ui.settingsOpen ? Theme.signal : Theme.hairline)
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
        LineIcon {
            anchors.centerIn: parent
            name: "gear"
            width: 13; height: 13
            color: mouse.containsMouse || Ui.settingsOpen ? Theme.signal : Theme.textSecondary
        }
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
