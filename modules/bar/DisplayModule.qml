import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// DisplayModule — compact monitor count / refresh-rate pill toggling DisplayPopup.
Module {
    id: root

    visible: true
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("%1 displays active. Activate to configure monitors").arg(DisplayService.activeCount)
    Accessible.onPressAction: Ui.displaysOpen = !Ui.displaysOpen
    Keys.onSpacePressed: Ui.displaysOpen = !Ui.displaysOpen
    Keys.onReturnPressed: Ui.displaysOpen = !Ui.displaysOpen

    readonly property var focusedMon: (DisplayService.monitors || []).find(m => m.focused) || (DisplayService.monitors || [])[0] || null

    BarWell {
        id: well
        mod: root
        active: Ui.displaysOpen || DisplayService.revertActive
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            LineIcon {
                name: "monitor"
                width: 12; height: 12
                color: DisplayService.revertActive ? Theme.warning : Theme.textSecondary
            }
            BarLabel {
                visible: root.density !== "icon"
                text: DisplayService.count > 1 ? (DisplayService.activeCount + " DISP") : (root.focusedMon ? (Math.round(root.focusedMon.refreshRate) + "Hz") : "DISP")
                baseColor: Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: Ui.displaysOpen = !Ui.displaysOpen
    }
}
