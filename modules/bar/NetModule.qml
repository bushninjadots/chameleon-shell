import QtQuick
import qs.services

// "● NET // OK" in lime. Offline = amber + [!] (warning look, never the selection color).
// Full density adds a second line: ↑ tx  ↓ rx MB/s.
Module {
    id: root
    readonly property bool ok: NetworkService.connected
    function mbs(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : (b / 1024).toFixed(0) + " KB/s" }
    implicitWidth: col.implicitWidth
    Column {
        id: col
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Row {
            spacing: 12
            Rectangle { width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: root.ok ? Theme.nominal : Theme.warning; visible: root.ok }
            BarLabel {
                text: root.ok ? "NET // OK" : "[!] NET // OFFLINE"
                color: root.ok ? Theme.nominal : Theme.warning
                strong: true
            }
        }
        BarLabel {
            visible: root.density === "full"
            x: 18
            text: "↑ " + root.mbs(NetworkService.txRate) + "  ↓ " + root.mbs(NetworkService.rxRate)
            font.pixelSize: Theme.sizeSm
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !Ui.editMode
                onClicked: if (root.bar) root.bar.connOpen = !root.bar.connOpen }
}
