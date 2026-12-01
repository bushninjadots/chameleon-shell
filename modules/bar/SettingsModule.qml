import QtQuick
import qs.services
import qs.components

// Gear button inside BarWell → toggles SYS.CFG (RuntimeCustomizer). Also bound to Super+I.
Module {
    id: root
    implicitWidth: 24; implicitHeight: 24
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Settings (SYS.CFG, Super+I)"
    Accessible.onPressAction: if (root.bar && !Ui.editMode) root.bar.settingsRequested()
    Keys.onSpacePressed: if (root.bar && !Ui.editMode) root.bar.settingsRequested()
    Keys.onReturnPressed: if (root.bar && !Ui.editMode) root.bar.settingsRequested()

    BarWell {
        mod: root
        padX: 0
        active: Ui.settingsOpen
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        LineIcon {
            name: "gear"
            width: 13; height: 13
            color: mouse.containsMouse || Ui.settingsOpen || root.activeFocus ? Theme.signal : Theme.textSecondary
        }
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -4 }
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.bar) root.bar.settingsRequested()
    }
}
