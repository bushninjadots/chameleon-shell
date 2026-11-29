import QtQuick
import qs.services
import qs.components

// "● NET // OK" in lime. Offline = amber + [!] (warning look, never the selection color).
// Full density adds a second line: ↑ tx  ↓ rx MB/s.
Module {
    id: root
    NetDemand { rates: root.density === "full" }   // rates shown only in full density
    readonly property bool ok: NetworkService.connected
    function mbs(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : (b / 1024).toFixed(0) + " KB/s" }
    implicitWidth: col.implicitWidth
    Column {
        id: col
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        Row {
            spacing: 6
            Rectangle { width: 4; height: 4; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: root.ok ? (root.accentName ? root.accentColor : Theme.nominal) : Theme.warning; visible: root.ok }
            BarLabel {
                text: root.ok ? "NET // OK" : "[!] NET // OFFLINE"
                ignoreTextOverride: !root.ok
                baseColor: root.ok ? (root.accentName ? root.accentColor : Theme.nominal) : Theme.warning
                strong: true
            }
        }
        BarLabel {
            visible: root.density === "full"
            x: 10
            text: "↑ " + root.mbs(NetworkService.txRate) + "  ↓ " + root.mbs(NetworkService.rxRate)
            font.pixelSize: Theme.sizeXs
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !Ui.editMode
                onClicked: if (root.bar) root.bar.connOpen = !root.bar.connOpen }
}
