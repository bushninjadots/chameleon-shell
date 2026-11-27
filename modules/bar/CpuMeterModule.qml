import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// CpuMeterModule — "CPU" muted label + 16-segment signal meter (fits main bar or notch tabs).
Module {
    id: root

    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        BarLabel {
            visible: root.density !== "icon"
            text: "CPU"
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
            variant: "signal"
            value: SystemStats.cpu
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
