import QtQuick
import qs.services
import qs.components

// Live status dot + Wi-Fi LineIcon inside a 24px tonal well. Faults switch to warning + [!].
// Full density includes inline ↑ tx  ↓ rx inside the well so everything stays single-line crisp.
Module {
    id: root
    readonly property bool connected: NetworkService.connected
    readonly property bool limited: NetworkService.state === "limited"
    readonly property bool healthy: connected && !limited
    readonly property bool full: density === "full"
    readonly property string rates: "↑" + mbs(NetworkService.txRate) + " ↓" + mbs(NetworkService.rxRate)
    implicitWidth: well.implicitWidth
    implicitHeight: 24
    // click: the Bento panel's Wi-Fi view, under this module
    function openPanel() {
        if (!root.bar || Ui.editMode) return
        root.bar.bentoAnchorX = root.mapToItem(null, root.width / 2, 0).x
        root.bar.toggleBento("wifi")
    }
    function mbs(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + "M" : (b / 1024).toFixed(0) + "K" }
    NetDemand { rates: root.density === "full" }   // rates shown only in full density
    Rectangle {
        id: well
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: row.implicitWidth + 16
        height: 24
        radius: root.wellRadius
        color: mouse.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: !root.healthy ? Theme.warning : Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Rectangle {
                width: 6; height: 6; radius: 3
                anchors.verticalCenter: parent.verticalCenter
                color: root.accentName ? root.accentColor : Theme.nominal
                visible: root.healthy
            }
            LineIcon {
                name: "wifi"
                width: 13; height: 13
                anchors.verticalCenter: parent.verticalCenter
                color: root.healthy ? Theme.text : Theme.warning
            }
            BarLabel {
                visible: root.density !== "icon"
                id: netWord
                text: !root.connected ? "[!] OFF" : root.limited ? "[!] LIM" : root.density === "compact" ? "OK" : "NET // OK"
                ignoreTextOverride: !root.healthy
                // R5: a status change drops the new word in where you look (no toast); instant under reduced motion
                transform: Translate { id: netDrop }
                onTextChanged: netMorph.restart()
                NumberAnimation { id: netMorph; target: netDrop; property: "y"; from: -5; to: 0; duration: Theme.animMs(180); easing.type: Easing.OutBack }
                baseColor: root.healthy ? Theme.text : Theme.warning
                font.pixelSize: Theme.sizeMd
                strong: true
                anchors.verticalCenter: parent.verticalCenter
            }
            BarLabel {
                visible: root.full && root.connected
                anchors.verticalCenter: parent.verticalCenter
                text: root.rates
                baseColor: Theme.textSecondary
                font.pixelSize: Theme.sizeSm
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: root.openPanel()
    }
}
