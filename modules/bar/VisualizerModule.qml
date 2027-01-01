import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.bar
import "../../components/vis/circuitVis.mjs" as V
import "../../components/vis/visShape.mjs" as VS

// Bar visualiser inside BarWell: the spectrum only (the MEDIA PLAYER module shows the track). Appears while music
// plays, folds to 0 width when idle or saving power (zero cava cost). No playback controls: a click
// steps to the next visualiser style, a right-click goes back to the previous one.
Module {
    id: root
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool shown: root.playing && !ContextProfile.lowMotion || Ui.editMode
    readonly property real visW: root.vertical ? 20 : density === "icon" ? 64 : density === "full" ? 140 : 100
    implicitWidth: root.shown ? well.implicitWidth : 0
    implicitHeight: root.vertical ? (root.shown ? well.implicitHeight : 0) : 24
    visible: root.shown
    activeFocusOnTab: root.shown && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Visualizer style " + String(vis.style || "")
    Accessible.onPressAction: ShellState.set("geometry", "global.visStyle", V.nextVisualizer(vis.style))
    Keys.onSpacePressed: ShellState.set("geometry", "global.visStyle", V.nextVisualizer(vis.style))
    Keys.onReturnPressed: ShellState.set("geometry", "global.visStyle", V.nextVisualizer(vis.style))
    tip: qsTr("Visualiser · click for the next style, right-click for the one before")

    BarWell {
        id: well
        mod: root
        active: false
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Row {
            spacing: 6
            LineIcon {
                visible: !root.playing && Ui.editMode
                name: "bars"
                width: 13
                height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
            }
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
        onClicked: e => ShellState.set("geometry", "global.visStyle",
            e.button === Qt.RightButton ? VS.previousVisualizer(vis.style) : V.nextVisualizer(vis.style))
    }
}
