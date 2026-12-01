import QtQuick
import qs.services

// CpuMemModule — interactive CPU + MEM percentage chip inside BarWell.
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "CPU and memory usage"
    Accessible.onPressAction: root.toggleDrawer()
    Keys.onSpacePressed: root.toggleDrawer()
    Keys.onReturnPressed: root.toggleDrawer()
    function toggleDrawer() { if (root.bar && !Ui.editMode) root.bar.drawerOpen = !root.bar.drawerOpen }

    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    BarWell {
        id: well
        mod: root
        active: root.bar ? root.bar.drawerOpen : false
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        BarLabel {
            text: root.vertical
                  ? (Math.round(SystemStats.cpu * 100) + "%\n" + Math.round(SystemStats.mem * 100) + "%")
                  : root.compactPressure
                  ? ("C " + Math.round(SystemStats.cpu * 100) + "% · M " + Math.round(SystemStats.mem * 100) + "%")
                  : ("CPU " + Math.round(SystemStats.cpu * 100) + "% · MEM " + Math.round(SystemStats.mem * 100) + "%")
            font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeMd
            horizontalAlignment: root.vertical ? Text.AlignHCenter : Text.AlignLeft
            strong: true
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggleDrawer()
    }
}
