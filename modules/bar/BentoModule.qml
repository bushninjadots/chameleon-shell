import QtQuick
import qs.services
import qs.components

// BentoModule — center-notch Control Center trigger: 2×2 bento glyph, SYS / SYS // CTRL label,
// vermilion active accent + bottom indicator strip while the 3-Bay Cockpit Slab is open.
Module {
    id: root
    readonly property bool open: root.bar ? root.bar.bentoView !== "" : false
    implicitWidth: well.implicitWidth
    implicitHeight: 24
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

    // V-12: Bento opened from the keyboard or IPC anchors its connector here, not at a fixed width - 230: every close
    // hands the anchor back to this (the SYS trigger); modules that open a view set their own first
    Connections {
        target: root.bar
        function onBentoViewChanged() { if (root.bar.bentoView === "") root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x }
    }
    Component.onCompleted: Qt.callLater(() => { if (root.bar && root.bar.bentoView === "") root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x })

    Rectangle {
        id: well
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: row.implicitWidth + 16
        height: 24
        radius: root.wellRadius
        color: root.open || mouse.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: root.open || root.activeFocus ? Theme.signal : Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }

        Row {
            id: row
            spacing: 6
            anchors.centerIn: parent
            LineIcon {
                name: "bento"
                width: 13; height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: root.open || root.activeFocus ? Theme.signal : (mouse.containsMouse ? Theme.text : Theme.textSecondary)
            }
            BarLabel {
                visible: root.density === "full"
                text: "CTRL"
                font.pixelSize: Theme.sizeSm
                strong: true
                baseColor: root.open || root.activeFocus ? Theme.signal : Theme.text
                anchors.verticalCenter: parent.verticalCenter
            }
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
