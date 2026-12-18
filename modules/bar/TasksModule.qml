import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// TasksModule — compact CPU/task bar chip toggling TaskManagerDrawer.
Module {
    id: root

    UsersDemand { service: SystemStats; active: root.visible && root.bar !== null }

    visible: true
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Task Manager, CPU %1 percent").arg(Math.round(SystemStats.cpu * 100))
    Accessible.onPressAction: Ui.tasksOpen = !Ui.tasksOpen
    Keys.onSpacePressed: Ui.tasksOpen = !Ui.tasksOpen
    Keys.onReturnPressed: Ui.tasksOpen = !Ui.tasksOpen

    readonly property int cpuPct: Math.round(SystemStats.cpu * 100)

    BarWell {
        id: well
        mod: root
        active: Ui.tasksOpen || root.cpuPct >= 75
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 5
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            LineIcon {
                name: "cpu"
                width: 12; height: 12
                color: root.cpuPct >= 75 ? Theme.text : Theme.textSecondary   // busy: full-strength ink (signal is for focus only)
            }
            BarLabel {
                visible: root.density !== "icon"
                text: root.cpuPct + "%"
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
        onClicked: Ui.tasksOpen = !Ui.tasksOpen
    }
}
