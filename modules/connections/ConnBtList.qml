pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

Item {
    required property var drawer
    Layout.fillWidth: true
    implicitHeight: NetworkService.btOn && NetworkService.btDevices.length > 0
                  ? Math.min(108, btListCol.implicitHeight + 6)
                  : 28

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        border.width: 1
        border.color: Theme.hairline
    }

    ConnLabel {
        visible: !NetworkService.btOn || NetworkService.btDevices.length === 0
        anchors.centerIn: parent
        text: !NetworkService.btOn ? "BLUETOOTH OFF" : "NO PAIRED DEVICES"
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
    }

    Flickable {
        visible: NetworkService.btOn && NetworkService.btDevices.length > 0
        anchors.fill: parent
        anchors.margins: 3
        contentHeight: btListCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: btListCol
            width: parent.width
            spacing: 2

            Repeater {
                model: NetworkService.btDevices

                Rectangle {
                    id: btRow
                    required property var modelData
                    readonly property bool isBusy: NetworkService.btBusyMac === modelData.mac
                    width: btListCol.width
                    height: 24
                    color: modelData.connected
                         ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                         : (btMouse.containsMouse ? Theme.surface : "transparent")
                    border.width: modelData.connected ? 1 : 0
                    border.color: Theme.nominal

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 6

                        Rectangle {
                            Layout.preferredWidth: 5; Layout.preferredHeight: 5; radius: 2
                            color: btRow.modelData.connected ? Theme.nominal : Theme.elevated
                        }

                        ConnLabel {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: btRow.modelData.name
                            color: btRow.modelData.connected ? Theme.nominal : Theme.text
                            font.weight: btRow.modelData.connected ? Font.Bold : Font.Medium
                        }

                        ConnLabel {
                            text: btRow.isBusy ? "..." : (btRow.modelData.connected ? "LINKED" : "CONN")
                            color: btRow.isBusy
                                 ? Theme.signal
                                 : (btRow.modelData.connected ? Theme.nominal : Theme.textSecondary)
                            font.pixelSize: Theme.sizeXs
                        }
                    }

                    PanelAction {
                        label: btRow.modelData.connected
                               ? qsTr("Disconnect %1").arg(btRow.modelData.name)
                               : qsTr("Connect %1").arg(btRow.modelData.name)
                        id: btMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !btRow.isBusy
                        cursorShape: Qt.PointingHandCursor
                        onActivated: btRow.modelData.connected
                                 ? NetworkService.btDisconnect(btRow.modelData.mac)
                                 : NetworkService.btConnect(btRow.modelData.mac)
                    }
                }
            }
        }
    }
}
