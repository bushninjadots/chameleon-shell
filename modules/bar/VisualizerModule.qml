import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.bar
import "../../components/vis/circuitVis.mjs" as V

// Bar visualiser inside BarWell: the spectrum only (the MEDIA PLAYER module shows the track). Appears while music
// plays, folds to 0 width when idle (zero cava cost). No playback controls: any click cycles the visualiser style.
Module {
    id: root
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool shown: root.playing || Ui.editMode
    readonly property real visW: root.vertical ? 20 : density === "icon" ? 64 : density === "full" ? 140 : 100
    implicitWidth: root.shown ? well.implicitWidth : 0
    implicitHeight: root.vertical ? (root.shown ? well.implicitHeight : 0) : 24
    visible: root.shown
    Accessible.role: Accessible.Button
    Accessible.name: "Visualizer style " + String(vis.style || "")
    Accessible.onPressAction: ShellState.set("geometry", "global.visStyle", V.nextVisualizer(vis.style))

    BarWell {
        id: well
        mod: root
        active: false
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }

        Row {
            spacing: 6
            SpectrumVis {
                id: vis
                width: root.visW
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                wanted: root.playing && !Ui.editMode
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
        onClicked: ShellState.set("geometry", "global.visStyle", V.nextVisualizer(vis.style))
    }
}
