import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// KbLayoutModule — compact keyboard layout chip (e.g. UK/US) + CapsLock indicator dot; click cycles layout.
Module {
    id: root

    visible: true
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Keyboard layout %1. Activate to switch layout").arg(InputWatchService.layoutName)
    Accessible.onPressAction: InputWatchService.cycleLayout()
    Keys.onSpacePressed: InputWatchService.cycleLayout()
    Keys.onReturnPressed: InputWatchService.cycleLayout()

    BarWell {
        id: well
        mod: root
        active: InputWatchService.capsOn
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 3
            rowSpacing: 3
            columnSpacing: 5
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            LineIcon {
                name: "keyboard"
                width: 12; height: 12
                color: InputWatchService.capsOn ? Theme.signal : Theme.textSecondary
            }
            BarLabel {
                visible: root.density !== "icon"
                text: InputWatchService.layoutCode
                baseColor: Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
            Rectangle {
                visible: InputWatchService.capsOn && !root.vertical
                width: 5; height: 5; radius: 2.5
                color: Theme.signal
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: InputWatchService.cycleLayout()
    }
}
