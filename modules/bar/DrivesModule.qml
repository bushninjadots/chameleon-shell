import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// DrivesModule — USB/removable drives bar pill (collapses to 0 width when empty unless in edit mode).
Module {
    id: root

    readonly property bool shown: DriveService.count > 0 || Ui.editMode
    readonly property bool anyMounted: DriveService.mountedCount > 0

    visible: true
    implicitWidth: root.shown ? well.implicitWidth : 0
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.shown && root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("%1 removable drives connected. Activate to manage mounts").arg(DriveService.count)
    Accessible.onPressAction: root.toggle()
    Keys.onSpacePressed: root.toggle()
    Keys.onReturnPressed: root.toggle()

    tip: (DriveService.count === 1 ? qsTr("1 USB drive") : qsTr("%1 USB drives").arg(DriveService.count)) + (root.anyMounted ? qsTr(", in use") : "") + qsTr(" · click to open or eject")

    function toggle() { Ui.drivesOpen = !Ui.drivesOpen }

    BarWell {
        id: well
        mod: root
        active: Ui.drivesOpen
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || root.density === "icon" ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            LineIcon {
                name: "usb"
                width: 12; height: 12
                color: root.anyMounted ? Theme.nominal : Theme.text
            }
            BarLabel {
                visible: root.density !== "icon"
                text: root.vertical ? String(DriveService.count) : ("USB · " + DriveService.count)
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
        enabled: !Ui.editMode && root.shown
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
}
