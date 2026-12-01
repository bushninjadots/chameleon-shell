import QtQuick
import qs.services
import qs.components

// BentoModule — center-notch Control Center trigger wrapped in BarWell.
// Vermilion active accent + bottom indicator strip while the 3-Bay Cockpit Slab is open.
Module {
    id: root
    readonly property bool open: root.bar ? root.bar.bentoView !== "" : false
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "System control center"
    Accessible.onPressAction: root.toggle()
    Keys.onSpacePressed: root.toggle()
    Keys.onReturnPressed: root.toggle()

    function toggle() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x; if (root.bar.bentoAnchorW !== undefined) root.bar.bentoAnchorW = root.width + 16
        root.bar.toggleBento("")
    }

    // V-12: Bento opened from the keyboard or IPC anchors its connector here; every close
    // hands the anchor back to this trigger.
    Connections {
        target: root.bar
        function onBentoViewChanged() { if (root.bar.bentoView === "") { root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x; if (root.bar.bentoAnchorW !== undefined) root.bar.bentoAnchorW = root.width + 16 } }
    }
    Component.onCompleted: Qt.callLater(() => { if (root.bar && root.bar.bentoView === "") { root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x; if (root.bar.bentoAnchorW !== undefined) root.bar.bentoAnchorW = root.width + 16 } })

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Row {
            spacing: 6
            LineIcon {
                name: "bento"
                width: 13; height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: root.open || root.activeFocus ? Theme.signal : (mouse.containsMouse ? Theme.text : Theme.textSecondary)
            }
            BarLabel {
                visible: !root.vertical && root.density === "full" && !root.compactPressure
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
