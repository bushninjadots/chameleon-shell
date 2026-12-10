pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.connections

// BentoVpnList — VPN profiles with on/off rows (moved from ConnectionsDrawer). Hidden when there are none.
ColumnLayout {
    id: vpn
    visible: NetworkService.vpns.length > 0
    spacing: Theme.spaceXs
    ConnSectionHeader { title: "VPN"; meta: NetworkService.vpns.length + " PROFILES" }
    Repeater {
        model: NetworkService.vpns
        Rectangle {
            id: vpnRow
            required property var modelData
            readonly property bool isBusy: NetworkService.vpnBusyName === modelData.name
            Layout.fillWidth: true
            implicitHeight: 24
            color: modelData.active ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                                    : (vpnMouse.containsMouse ? Theme.surface : Theme.base)
            border.width: 1
            border.color: modelData.active ? Theme.nominal : Theme.hairline
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceSm; anchors.rightMargin: Theme.spaceSm
                spacing: Theme.spaceSm
                BentoLabel { text: vpnRow.modelData.type; color: vpnRow.modelData.active ? Theme.nominalInk : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                BentoLabel { Layout.fillWidth: true; text: vpnRow.modelData.name; color: vpnRow.modelData.active ? Theme.nominalInk : Theme.text }
                BentoLabel {
                    text: vpnRow.isBusy ? "..." : (vpnRow.modelData.active ? "ON" : "OFF")
                    color: vpnRow.isBusy ? Theme.signalInk : (vpnRow.modelData.active ? Theme.nominalInk : Theme.textSecondary)
                    font.pixelSize: Theme.sizeXs
                }
            }
            PanelAction {
                id: vpnMouse
                label: vpnRow.modelData.active ? qsTr("Disable %1").arg(vpnRow.modelData.name) : qsTr("Enable %1").arg(vpnRow.modelData.name)
                anchors.fill: parent
                hoverEnabled: true
                enabled: NetworkService.vpnBusyName === ""
                cursorShape: Qt.PointingHandCursor
                onActivated: NetworkService.vpnToggle(vpnRow.modelData.name, vpnRow.modelData.active, vpnRow.modelData.uuid)
            }
        }
    }
}
