import QtQuick
import qs.services
import qs.components

// SysStatusModule — live nominal dot + decoded status readout inside BarWell.
Module {
    id: root
    readonly property bool hot: SystemStats.cpu > 0.9
    implicitWidth: well.implicitWidth
    implicitHeight: 24
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    Decoder { id: status; target: root.hot ? "[!] SYS.STATUS // LOAD" : "SYS.STATUS // NOMINAL" }
    BarWell {
        id: well
        mod: root
        fault: root.hot

        Row {
            spacing: 6
            Rectangle {
                visible: !root.hot
                width: 6; height: 6; radius: 3
                anchors.verticalCenter: parent.verticalCenter
                color: root.accentName ? root.accentColor : Theme.nominal
            }
            BarLabel {
                visible: root.density !== "icon"
                anchors.verticalCenter: parent.verticalCenter
                text: (root.density === "compact" || root.compactPressure)
                      ? (root.hot ? "[!] LOAD" : "SYS.OK") : status.shown
                ignoreTextOverride: root.hot
                baseColor: root.hot ? Theme.warning : (root.accentName ? root.accentColor : Theme.nominal)
                font.pixelSize: Theme.sizeSm
                strong: true
            }
        }
    }
}
