import QtQuick
import qs.services
import qs.components

// SysStatusModule — live nominal dot + decoded status readout inside BarWell.
Module {
    id: root
    readonly property bool hot: SystemStats.cpu > 0.9
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    Component.onCompleted: SystemStats.users++
    Component.onDestruction: SystemStats.users--

    Decoder { id: status; target: root.hot ? "[!] SYS.STATUS // LOAD" : "SYS.STATUS // NOMINAL" }
    BarWell {
        id: well
        mod: root
        fault: root.hot

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 6
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Rectangle {
                visible: !root.hot
                width: 6; height: 6; radius: 3
                color: root.accentName ? root.accentColor : Theme.nominal
            }
            BarLabel {
                visible: root.density !== "icon"
                text: (root.vertical || root.density === "compact" || root.compactPressure)
                      ? (root.hot ? "LOAD" : "OK") : status.shown
                ignoreTextOverride: root.hot
                baseColor: root.hot ? Theme.warning : (root.accentName ? root.accentColor : Theme.nominal)
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }
}
