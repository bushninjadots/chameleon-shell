import QtQuick
import qs.services
import qs.components

// BentoModule — center-notch Control Center trigger: 2×2 bento glyph, SYS / SYS // CTRL label,
// vermilion active accent + bottom indicator strip while the 3-Bay Cockpit Slab is open.
Module {
    id: root
    readonly property bool open: root.bar ? root.bar.bentoView !== "" : false
    implicitWidth: row.implicitWidth
    implicitHeight: 20
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "System control center"
    Accessible.onPressAction: root.toggle()
    Keys.onSpacePressed: root.toggle()
    Keys.onReturnPressed: root.toggle()

    function toggle() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        root.bar.toggleBento("")
    }

    Row {
        id: row
        spacing: 5
        anchors.verticalCenter: parent.verticalCenter
        LineIcon {
            name: "bento"
            width: 12; height: 12
            anchors.verticalCenter: parent.verticalCenter
            color: root.open || root.activeFocus ? Theme.signal : (mouse.containsMouse ? Theme.text : Theme.textSecondary)
        }
        BarLabel {
            visible: root.density !== "icon"
            text: root.density === "full" ? "SYS // CTRL" : "SYS"
            baseColor: root.open || root.activeFocus ? Theme.signal : Theme.text
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    Rectangle {
        visible: root.open
        height: 2; radius: 1
        color: Theme.signal
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: -2 }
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
