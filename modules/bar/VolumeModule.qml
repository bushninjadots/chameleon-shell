import QtQuick
import qs.services

// Activate to open audio devices. Scroll or right-click when an output is available.
Module {
    id: root
    implicitWidth: label.implicitWidth
    readonly property bool hasOutput: Boolean(AudioService.sink && AudioService.sink.audio)
    // left click: the Bento panel's audio view, under this module
    function openPanel() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        root.bar.toggleBento("audio")
    }
    RollingLabel {   // the percentage rolls as you scroll (inspiration R2)
        id: label
        anchors.verticalCenter: parent.verticalCenter
        text: !root.hasOutput ? "NO OUTPUT"
              : AudioService.muted ? "VOL MUTE" : "VOL " + Math.round(AudioService.volume * 100) + "%"
        baseColor: AudioService.muted ? Theme.muted : Theme.text
        strong: true
    }
    // left click = Bento audio view, right click = mute
    MouseArea { anchors.fill: parent; acceptedButtons: root.hasOutput ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton; cursorShape: Qt.PointingHandCursor; enabled: !Ui.editMode
                onClicked: e => e.button === Qt.RightButton ? AudioService.toggleMute() : root.openPanel() }
    WheelHandler { enabled: !Ui.editMode && root.hasOutput; onWheel: e => AudioService.setVolume(Math.max(0, Math.min(1, AudioService.volume + (e.angleDelta.y > 0 ? 0.02 : -0.02)))) }
}
