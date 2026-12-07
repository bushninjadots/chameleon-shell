pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Bluetooth device list: paired devices (connect / disconnect / forget) and
// nearby devices found by the last scan (pair). One click is the whole action.
Item {
    id: root
    Layout.fillWidth: true
    readonly property bool hasAny: NetworkService.btDevices.length > 0 || NetworkService.btNearby.length > 0
    implicitHeight: !NetworkService.btOn ? 28 : Math.min(190, listCol.implicitHeight + 8)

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
        color: NetworkService.btScanning ? Theme.signal : Theme.muted
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
    }

    Flickable {
        visible: NetworkService.btOn && root.hasAny
        anchors.fill: parent
        anchors.margins: 3
        contentHeight: listCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: listCol
            width: parent.width
            spacing: 2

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
                        anchors.leftMargin: 6
                        anchors.rightMargin: 24
                        spacing: 6
                        Rectangle {
                            Layout.preferredWidth: 5; Layout.preferredHeight: 5; radius: 2
                            color: pairedRow.modelData.connected ? Theme.nominal : Theme.elevated
                        }
                        ConnLabel {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: pairedRow.modelData.name
                            color: pairedRow.modelData.connected ? Theme.nominal : Theme.text
                            font.weight: pairedRow.modelData.connected ? Font.Bold : Font.Medium
                        }
                        ConnLabel {
                            text: pairedRow.isBusy ? "…" : (pairedRow.modelData.connected ? "LINKED" : "CONNECT")
                            color: pairedRow.isBusy ? Theme.signal
                                 : (pairedRow.modelData.connected ? Theme.nominal : Theme.textSecondary)
                            font.pixelSize: Theme.sizeXs
                        }
                    }

                    PanelAction {
                        id: pairedMouse
                        anchors.fill: parent
                        anchors.rightMargin: 20
                        hoverEnabled: true
                        enabled: !pairedRow.isBusy
                        cursorShape: Qt.PointingHandCursor
                        onActivated: pairedRow.modelData.connected
                                 ? NetworkService.btDisconnect(pairedRow.modelData.mac)
                                 : NetworkService.btConnect(pairedRow.modelData.mac)
                    }

                    ConnLabel {
                        anchors.right: parent.right; anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: "×"
                        color: forgetMouse.containsMouse ? Theme.warning : Theme.muted
                        font.pixelSize: Theme.sizeMd
                        font.weight: Font.Bold
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Forget %1").arg(pairedRow.modelData.name)
                        MouseArea {
                            id: forgetMouse
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            enabled: !pairedRow.isBusy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkService.btForget(pairedRow.modelData.mac)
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
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 6
                        Rectangle {
                            Layout.preferredWidth: 5; Layout.preferredHeight: 5; radius: 2
                            color: Theme.elevated
                        }
                        ConnLabel {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: nearbyRow.modelData.name
                            color: Theme.text
                        }
                        ConnLabel {
                            text: nearbyRow.isBusy ? "…" : "PAIR"
                            color: nearbyRow.isBusy ? Theme.signal : Theme.textSecondary
                            font.pixelSize: Theme.sizeXs
                            font.weight: Font.Bold
                        }
                    }
                    PanelAction {
                        id: nearbyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !nearbyRow.isBusy
                        cursorShape: Qt.PointingHandCursor
                        onActivated: NetworkService.btPair(nearbyRow.modelData.mac)
                    }
                }
            }
        }
    }
}
