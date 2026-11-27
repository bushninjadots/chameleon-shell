import QtQuick
import qs.services

// "VOL 74%". Scroll to change, click to mute.
Module {
    id: root
    implicitWidth: label.implicitWidth
    BarLabel {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        text: AudioService.muted ? "VOL MUTE" : "VOL " + Math.round(AudioService.volume * 100) + "%"
        baseColor: AudioService.muted ? Theme.muted : Theme.text
        strong: true
    }
    // left click = mixer drawer, right click = mute
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; enabled: !Ui.editMode
                onClicked: e => e.button === Qt.RightButton ? AudioService.toggleMute() : (root.bar && (root.bar.mixerOpen = !root.bar.mixerOpen)) }
    WheelHandler { onWheel: e => AudioService.setVolume(Math.max(0, Math.min(1.5, AudioService.volume + (e.angleDelta.y > 0 ? 0.02 : -0.02)))) }
}
