import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// CpuMeterModule — compact "CPU" label, 12-segment decor meter, and live % inside BarWell.
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: 24
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    BarWell {
        id: well
        mod: root
        fault: SystemStats.cpu > 0.9

        Row {
            spacing: 6
            BarLabel {
                visible: root.density !== "icon"
                text: "CPU"
                baseColor: Theme.muted
                font.pixelSize: Theme.sizeSm
                strong: true
                anchors.verticalCenter: parent.verticalCenter
            }
            SegmentedMeter {
                width: 68
                height: 10
                padding: 2
                gap: 1
                segments: 12
                variant: "decor"
                activeColor: root.accentName ? root.accentColor : Theme.decor
                value: SystemStats.cpu
                anchors.verticalCenter: parent.verticalCenter
            }
            BarLabel {
                visible: root.density !== "icon" && !root.compactPressure
                text: Math.round(SystemStats.cpu * 100) + "%"
                baseColor: SystemStats.cpu > 0.9 ? Theme.warning : Theme.text
                font.pixelSize: Theme.sizeSm
                strong: true
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
