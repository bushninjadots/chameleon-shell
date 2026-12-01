import QtQuick
import qs.services
import qs.components

// Volume LineIcon + rolling % readout inside a 24px tonal well.
// Activate to open audio devices. Scroll or right-click when an output is available.
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: 24
    readonly property bool hasOutput: Boolean(AudioService.sink && AudioService.sink.audio)
    // left click: the Bento panel's audio view, under this module
    function openPanel() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        root.bar.toggleBento("audio")
    }
    Rectangle {
        id: well
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: row.implicitWidth + 16
        height: 24
        radius: root.wellRadius
        color: mouse.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            LineIcon {
                name: (!root.hasOutput || AudioService.muted) ? "volMute" : "vol"
                width: 13; height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: (!root.hasOutput || AudioService.muted) ? Theme.muted : Theme.text
            }
            RollingLabel {   // the percentage rolls as you scroll (inspiration R2)
                id: label
                visible: root.density !== "icon"
                anchors.verticalCenter: parent.verticalCenter
                text: !root.hasOutput ? "NO OUT"
                      : AudioService.muted ? "MUTE" : Math.round(AudioService.volume * 100) + "%"
                baseColor: AudioService.muted ? Theme.muted : Theme.text
                pixelSize: Theme.sizeMd
                strong: true
            }
        }
    }
    // left click = Bento audio view, right click = mute
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.hasOutput ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: e => e.button === Qt.RightButton ? AudioService.toggleMute() : root.openPanel()
    }
    WheelHandler { enabled: !Ui.editMode && root.hasOutput; onWheel: e => AudioService.setVolume(Math.max(0, Math.min(1, AudioService.volume + (e.angleDelta.y > 0 ? 0.02 : -0.02)))) }
}
