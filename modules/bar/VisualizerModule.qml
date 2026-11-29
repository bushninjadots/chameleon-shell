import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.bar
import "../../components/vis/circuitVis.mjs" as V

// Bar visualiser module — the shared SpectrumVis in the bar (evil-disco's 8 styles, chosen in SYS.CFG).
// Width by density, like evil-disco's sizes: icon 72 · compact 112 · full 168. Holds the audio stream only
// while a player is actually playing. At rest it folds to zero width (its slot then drops out of the row), so an
// idle flat line no longer pulls the centre group off the screen's centre line. Edit mode keeps it open to grab.
// Left click: media drawer.  Right click: next style (saved, so every visualiser follows).
Module {
    id: root
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property real openWidth: density === "icon" ? 72 : density === "full" ? 168 : 112
    implicitWidth: playing || Ui.editMode ? openWidth : 0
    implicitHeight: 18
    clip: true
    Behavior on implicitWidth { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    SpectrumVis {
        id: vis
        anchors.fill: parent
        wanted: root.playing && !Ui.editMode
    }
    MouseArea {
        anchors.fill: parent
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.RightButton) ShellState.set("geometry", "global.visStyle", V.nextVisualizer(vis.style))
            else if (root.bar) root.bar.drawerOpen = !root.bar.drawerOpen
        }
    }
}
