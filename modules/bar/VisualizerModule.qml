import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.bar
import "../../components/vis/circuitVis.mjs" as V

// Bar visualiser + active MPRIS title inside BarWell. Folds to 0 width when idle (zero cava cost).
Module {
    id: root
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool shown: root.playing || Ui.editMode
    readonly property real visW: root.vertical ? 20 : density === "icon" ? 56 : density === "full" ? 112 : 76
    implicitWidth: root.shown ? well.implicitWidth : 0
    implicitHeight: root.vertical ? (root.shown ? well.implicitHeight : 0) : 24
    visible: root.shown

    BarWell {
        id: well
        mod: root
        active: root.bar ? root.bar.drawerOpen : false
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }

        Row {
            spacing: 6
            LineIcon {
                name: "note"
                width: 11; height: 11
                anchors.verticalCenter: parent.verticalCenter
                color: root.playing ? Theme.nominal : Theme.textSecondary
            }
            SpectrumVis {
                id: vis
                width: root.visW
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                wanted: root.playing && !Ui.editMode
            }
            BarLabel {
                visible: root.playing && root.density !== "icon" && !root.compactPressure && MprisService.title !== ""
                width: Math.min(implicitWidth, 104)
                elide: Text.ElideRight
                text: MprisService.title
                baseColor: Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.RightButton) ShellState.set("geometry", "global.visStyle", V.nextVisualizer(vis.style))
            else if (root.bar) root.bar.drawerOpen = !root.bar.drawerOpen
        }
    }
}
