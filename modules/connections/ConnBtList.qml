pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.island

// Bluetooth device list: paired devices (connect / disconnect / forget) and
// nearby devices found by the last scan (pair). No inner scroll area: the
// popout's own flickable scrolls the whole panel, so the list is reachable.
Item {
    id: root
    Layout.fillWidth: true
    readonly property bool hasAny: NetworkService.btDevices.length > 0 || NetworkService.btNearby.length > 0
    property bool scanInEmptyState: false
    readonly property bool emptyScanVisible: scanInEmptyState && NetworkService.btOn && !hasAny
    implicitHeight: NetworkService.btOn && hasAny ? listCol.implicitHeight + 8 : 32

    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(7)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.52)
        border.width: 1
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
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
        visible: NetworkService.btOn && !root.hasAny && !root.emptyScanVisible
        anchors.centerIn: parent
        text: NetworkService.btScanning ? qsTr("SCANNING…") : qsTr("NO DEVICES — SCAN")
        color: NetworkService.btScanning ? Theme.signal : Theme.muted
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
    }

    RowLayout {
        visible: root.emptyScanVisible
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 4
        spacing: 6
        ConnLabel {
            Layout.fillWidth: true
            text: NetworkService.btScanning ? qsTr("SCANNING…") : qsTr("NO DEVICES FOUND")
            color: Theme.textSecondary
            elide: Text.ElideRight
        }
        IslandButton {
            text: qsTr("SCAN")
            label: qsTr("Find nearby Bluetooth devices")
            enabled: !NetworkService.btScanning
            onActivated: NetworkService.scanBt()
        }
    }

    Column {
        id: listCol
        visible: NetworkService.btOn && root.hasAny
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 3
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
                radius: Theme.corner(5)
                clip: true
                color: modelData.connected ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.12) : "transparent"
                border.width: modelData.connected ? 1 : 0
                border.color: Theme.nominal
                InkPointerReaction { z: 0; radius: Theme.corner(5); selected: pairedRow.modelData.connected; accent: Theme.nominal; showRail: pairedRow.modelData.connected }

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
                        text: pairedRow.isBusy ? "WAIT…" : (pairedRow.modelData.connected ? "LINKED" : "CONNECT")
                        color: pairedRow.isBusy ? Theme.signal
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
                    anchors.right: parent.right; anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20; height: 24
                    ConnLabel {
                        anchors.centerIn: parent
                        text: "×"
                        color: forgetAction.containsMouse ? Theme.warning : Theme.muted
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
                radius: Theme.corner(5)
                clip: true
                color: "transparent"
                InkPointerReaction { z: 0; radius: Theme.corner(5); accent: Theme.signal }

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
                        text: nearbyRow.isBusy ? "WAIT…" : "PAIR"
                        color: nearbyRow.isBusy ? Theme.signal : Theme.textSecondary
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
