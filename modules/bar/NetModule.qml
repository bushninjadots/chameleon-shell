import QtQuick
import qs.services
import qs.components

// The dot carries the healthy accent. Limited and offline links use amber and [!].
// Full density adds a second line: ↑ tx  ↓ rx. Both lines use fixed line heights so the stack fits the bar;
// a bar too short for two lines gets the rates inline on the status line instead.
Module {
    id: root
    NetDemand { rates: root.density === "full" }   // rates shown only in full density
    readonly property bool connected: NetworkService.connected
    readonly property bool limited: NetworkService.state === "limited"
    readonly property bool healthy: connected && !limited
    readonly property bool full: density === "full"
    readonly property real room: bar ? bar.barH - 2 : 24
    readonly property bool stacked: full && connected && room >= 22
    readonly property string rates: "↑ " + mbs(NetworkService.txRate) + "  ↓ " + mbs(NetworkService.rxRate)
    // click: the Bento panel's Wi-Fi view, under this module
    function openPanel() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        root.bar.toggleBento("wifi")
    }
    function mbs(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : (b / 1024).toFixed(0) + " KB/s" }
    implicitWidth: col.implicitWidth
    implicitHeight: Math.max(20, col.implicitHeight)
    Column {
        id: col
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        Row {
            spacing: 6
            Rectangle { width: 4; height: 4; radius: 2; anchors.verticalCenter: parent.verticalCenter; color: root.accentName ? root.accentColor : Theme.nominal; visible: root.healthy }
            BarLabel {
                text: !root.connected ? "[!] NET // OFFLINE" : root.limited ? "[!] NET // LIMITED" : "NET // OK"
                ignoreTextOverride: !root.healthy
                baseColor: root.healthy ? Theme.text : Theme.warning
                strong: true
                lineHeightMode: Text.FixedHeight
                lineHeight: root.stacked ? Theme.sizeMd + 1 : Theme.sizeMd + 4
            }
            BarLabel {
                visible: root.full && root.connected && !root.stacked
                anchors.verticalCenter: parent.verticalCenter
                text: root.rates
                font.pixelSize: Theme.sizeXs
            }
        }
        // leftPadding, not x: Column ignores a child's x when it measures its width, which let the
        // rate line overhang into the next module.
        BarLabel {
            visible: root.stacked
            leftPadding: root.healthy ? 10 : 0
            text: root.rates
            font.pixelSize: Theme.sizeXs
            lineHeightMode: Text.FixedHeight
            lineHeight: Theme.sizeXs + 1
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !Ui.editMode
                onClicked: root.openPanel() }
}
