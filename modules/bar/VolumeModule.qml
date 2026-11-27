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
        color: AudioService.muted ? Theme.muted : Theme.text
        strong: true
    }
    MouseArea { anchors.fill: parent; onClicked: AudioService.toggleMute() }
    WheelHandler { onWheel: e => AudioService.setVolume(Math.max(0, Math.min(1.5, AudioService.volume + (e.angleDelta.y > 0 ? 0.02 : -0.02)))) }
}
