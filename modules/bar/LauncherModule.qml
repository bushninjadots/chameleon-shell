import QtQuick
import qs.services
import qs.components

// Search button inside BarWell → toggles the app launcher (same as the `launcher` IPC call / Super+Space).
Module {
    id: root
    implicitWidth: well.implicitWidth; implicitHeight: well.implicitHeight
    readonly property bool open: Ui.launcherOpen && Ui.launcherMode === "apps"
    function toggle() {
        if (Ui.editMode) return
        if (root.open) Ui.launcherOpen = false
        else { Ui.launcherMode = "apps"; Ui.launcherOpen = true }
    }
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("App launcher")
    Accessible.onPressAction: root.toggle()
    Keys.onSpacePressed: root.toggle()
    Keys.onReturnPressed: root.toggle()

    tip: root.open ? "" : qsTr("Search apps (Super+Space)")

    BarWell {
        id: well
        mod: root
        padX: 0
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        LineIcon {
            name: "lens"
            width: 13; height: 13
            color: root.open || root.activeFocus ? Theme.signal : mouse.containsMouse ? Theme.text : Theme.textSecondary
        }
    }
    MouseArea {
        id: mouse
        anchors { fill: parent; margins: -4 }
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
}
