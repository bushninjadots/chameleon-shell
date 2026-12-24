import QtQuick
import qs.services
import qs.components
import qs.modules.island

// Power button. With Inkline on it opens the bar's own power page (modules/island/PowerBody); otherwise the power menu, as its
// shortcut does.
Module {
    id: root
    implicitWidth: well.implicitWidth; implicitHeight: well.implicitHeight
    readonly property bool paged: Boolean(root.bar && root.bar.popouts && root.bar.ink && root.bar.ink.on)
    readonly property bool open: root.paged ? host.open : Ui.powerOpen
    function toggle() {
        if (Ui.editMode) return
        if (root.paged) host.toggle(); else Ui.powerOpen = !Ui.powerOpen
    }
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Power")
    Accessible.onPressAction: root.toggle()
    Keys.onSpacePressed: root.toggle()
    Keys.onReturnPressed: root.toggle()

    tip: root.open ? "" : qsTr("Lock, sleep, restart or shut down")

    IslandPopupHost { id: host; module: root; pageKey: root.paged ? "power" : ""; popup: "" }
    BarWell {
        id: well
        mod: root
        padX: 0
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus
        LineIcon {
            name: "power"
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
