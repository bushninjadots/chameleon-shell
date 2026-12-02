import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// AudioMeterModule — compact "AUD" muted label + 16-segment nominal meter. Click to mute, scroll to adjust.
Module {
    id: root

    implicitWidth: row.implicitWidth
    Accessible.role: Accessible.Slider
    Accessible.name: "Audio volume " + Math.round(AudioService.volume * 100) + "%" + (AudioService.muted ? ", muted" : "")
    Accessible.onPressAction: AudioService.toggleMute()
    Accessible.onIncreaseAction: AudioService.setVolume(AudioService.volume + 0.05)
    Accessible.onDecreaseAction: AudioService.setVolume(AudioService.volume - 0.05)

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        BarLabel {
            visible: root.density !== "icon"
            text: "AUD"
            baseColor: Theme.muted
            font.pixelSize: Theme.sizeSm
            strong: true
            anchors.verticalCenter: parent.verticalCenter
        }

        SegmentedMeter {
            width: 92
            height: 10
            padding: 2
            gap: 1
            segments: 16
            variant: "nominal"
            activeColor: root.accentName ? root.accentColor : Theme.nominal
            value: AudioService.muted ? 0 : AudioService.volume
            opacity: AudioService.muted ? 0.45 : 1.0
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: AudioService.toggleMute()
    }

    WheelStepper { enabled: !Ui.editMode; pxPerStep: 20; onStepped: dir => AudioService.setVolume(AudioService.volume + dir * 0.02) }   // j8t
}
