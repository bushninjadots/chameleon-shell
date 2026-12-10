pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Bluetooth device list: paired devices (connect / disconnect / forget) and
// nearby devices found by the last scan (pair). No inner scroll area: the
// popout's own flickable scrolls the whole panel, so the list is reachable.
Item {
    id: root
    Layout.fillWidth: true
    readonly property bool hasAny: NetworkService.btDevices.length > 0 || NetworkService.btNearby.length > 0
    implicitHeight: !NetworkService.btOn ? 28 : listCol.implicitHeight + 8

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        border.width: 1
        border.color: Theme.hairline
    }

    ConnLabel {
        visible: !NetworkService.btOn
        anchors.centerIn: parent
        text: "BLUETOOTH OFF"
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
    }

    ConnLabel {
        visible: NetworkService.btOn && !root.hasAny
        anchors.centerIn: parent
        text: NetworkService.btScanning ? qsTr("SCANNING…") : qsTr("NO DEVICES — SCAN")
        color: NetworkService.btScanning ? Theme.signalInk : Theme.muted
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
    }

    Column {
        id: listCol
        visible: NetworkService.btOn && root.hasAny
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 3
        spacing: Theme.spaceXxs

        ConnLabel {
            visible: NetworkService.btDevices.length > 0
            width: parent.width
            text: "PAIRED"
            color: Theme.muted
            font.pixelSize: Theme.sizeXs
            font.weight: Font.Medium
        }
        Repeater {
            model: NetworkService.btDevices
            Rectangle {
                id: pairedRow
                required property var modelData
                readonly property bool isBusy: NetworkService.btBusyMac === modelData.mac
                width: listCol.width
                height: 24
                color: modelData.connected
                     ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                     : (pairedMouse.containsMouse ? Theme.surface : "transparent")
                border.width: modelData.connected ? 1 : 0
                border.color: Theme.nominal

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spaceSm
                    anchors.rightMargin: 24
                    spacing: Theme.spaceSm
                    Rectangle {
                        Layout.preferredWidth: 5; Layout.preferredHeight: 5; radius: Theme.radiusXs
                        color: pairedRow.modelData.connected ? Theme.nominal : Theme.elevated
                    }
                    ConnLabel {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: pairedRow.modelData.name
                        color: pairedRow.modelData.connected ? Theme.nominalInk : Theme.text
                        font.weight: pairedRow.modelData.connected ? Font.Bold : Font.Medium
                    }
                    ConnLabel {
                        text: pairedRow.isBusy ? "WAIT…" : (pairedRow.modelData.connected ? "LINKED" : "CONNECT")
                        color: pairedRow.isBusy ? Theme.signalInk
                             : (pairedRow.modelData.connected ? Theme.nominal : Theme.textSecondary)
                        font.pixelSize: Theme.sizeXs
                    }
                }

                PanelAction {
                    id: pairedMouse
                    anchors.fill: parent
                    anchors.rightMargin: 24
                    label: pairedRow.modelData.connected
                           ? qsTr("Disconnect from %1").arg(pairedRow.modelData.name)
                           : qsTr("Connect to %1").arg(pairedRow.modelData.name)
                    hoverEnabled: true
                    enabled: !pairedRow.isBusy
                    cursorShape: Qt.PointingHandCursor
                    onActivated: pairedRow.modelData.connected
                             ? NetworkService.btDisconnect(pairedRow.modelData.mac)
                             : NetworkService.btConnect(pairedRow.modelData.mac)
                }

                Item {
                    anchors.right: parent.right; anchors.rightMargin: Theme.spaceXxs
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20; height: 24
                    ConnLabel {
                        anchors.centerIn: parent
                        text: "×"
                        color: forgetAction.containsMouse ? Theme.warningInk : Theme.muted
                        font.pixelSize: Theme.sizeMd
                        font.weight: Font.Bold
                    }
                    PanelAction {
                        id: forgetAction
                        anchors.fill: parent
                        label: qsTr("Forget %1").arg(pairedRow.modelData.name)
                        hoverEnabled: true
                        enabled: !pairedRow.isBusy
                        cursorShape: Qt.PointingHandCursor
                        onActivated: NetworkService.btForget(pairedRow.modelData.mac)
                    }
                }
            }
        }

        ConnLabel {
            visible: NetworkService.btNearby.length > 0
            width: parent.width
            text: "NEARBY"
            color: Theme.muted
            font.pixelSize: Theme.sizeXs
            font.weight: Font.Medium
        }
        Repeater {
            model: NetworkService.btNearby
            Rectangle {
                id: nearbyRow
                required property var modelData
                readonly property bool isBusy: NetworkService.btBusyMac === modelData.mac
                width: listCol.width
                height: 24
                color: nearbyMouse.containsMouse ? Theme.surface : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.spaceSm
                    anchors.rightMargin: Theme.spaceSm
                    spacing: Theme.spaceSm
                    Rectangle {
                        Layout.preferredWidth: 5; Layout.preferredHeight: 5; radius: Theme.radiusXs
                        color: Theme.elevated
                    }
                    ConnLabel {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: nearbyRow.modelData.name
                        color: Theme.text
                    }
                    ConnLabel {
                        text: nearbyRow.isBusy ? "WAIT…" : "PAIR"
                        color: nearbyRow.isBusy ? Theme.signalInk : Theme.textSecondary
                        font.pixelSize: Theme.sizeXs
                        font.weight: Font.Bold
                    }
                }
                PanelAction {
                    id: nearbyMouse
                    anchors.fill: parent
                    label: qsTr("Pair %1").arg(nearbyRow.modelData.name)
                    hoverEnabled: true
                    enabled: !nearbyRow.isBusy
                    cursorShape: Qt.PointingHandCursor
                    onActivated: NetworkService.btPair(nearbyRow.modelData.mac)
                }
            }
        }
    }
}
