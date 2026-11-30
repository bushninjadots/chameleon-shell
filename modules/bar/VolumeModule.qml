import QtQuick
import qs.services

// "VOL 74%". Scroll to change, click to mute.
Module {
    id: root
    implicitWidth: label.implicitWidth
    // left click: the Bento panel's audio view, under this module
    function openPanel() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        root.bar.toggleBento("audio")
    }
    BarLabel {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        text: AudioService.muted ? "VOL MUTE" : "VOL " + Math.round(AudioService.volume * 100) + "%"
        baseColor: AudioService.muted ? Theme.muted : Theme.text
        strong: true
    }
    // left click = Bento audio view, right click = mute
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; enabled: !Ui.editMode
                onClicked: e => e.button === Qt.RightButton ? AudioService.toggleMute() : root.openPanel() }
    WheelHandler { enabled: !Ui.editMode; onWheel: e => AudioService.setVolume(Math.max(0, Math.min(1, AudioService.volume + (e.angleDelta.y > 0 ? 0.02 : -0.02)))) }
}
