import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// AudioMeterModule — "AUD" muted label + 16-segment nominal meter. Click to mute, scroll to adjust.
Module {
    id: root

    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        BarLabel {
            visible: root.density !== "icon"
            text: "AUD"
            color: Theme.muted
            font.pixelSize: Theme.sizeSm
            strong: true
            anchors.verticalCenter: parent.verticalCenter
        }

        SegmentedMeter {
            width: 118
            height: 14
            padding: 3
            gap: 2
            segments: 16
            variant: "nominal"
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

    WheelHandler {
        onWheel: (e) => AudioService.setVolume(AudioService.volume + (e.angleDelta.y > 0 ? 0.02 : -0.02))
    }
}
