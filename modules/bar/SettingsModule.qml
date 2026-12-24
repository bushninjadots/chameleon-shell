import QtQuick
import qs.services
import qs.components

// Gear button inside BarWell → toggles Settings (RuntimeCustomizer). Also bound to Super+I.
Module {
    id: root
    implicitWidth: well.implicitWidth; implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Settings (Super+I)"
    Accessible.onPressAction: if (root.bar && !Ui.editMode) root.bar.settingsRequested()
    Keys.onSpacePressed: if (root.bar && !Ui.editMode) root.bar.settingsRequested()
    Keys.onReturnPressed: if (root.bar && !Ui.editMode) root.bar.settingsRequested()

    tip: Ui.settingsOpen ? "" : qsTr("Settings (Super+I)")

    BarWell {
        id: well
        mod: root
        padX: 0
        active: Ui.settingsOpen
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        LineIcon {
            name: "gear"
            width: 13; height: 13
            color: Ui.settingsOpen || root.activeFocus ? Theme.signal : mouse.containsMouse ? Theme.text : Theme.textSecondary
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
