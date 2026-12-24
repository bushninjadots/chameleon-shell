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
    spacing: 4
    ConnSectionHeader { title: "VPN"; meta: NetworkService.vpns.length + (NetworkService.vpns.length === 1 ? " PROFILE" : " PROFILES") }
    Repeater {
        model: NetworkService.vpns
        Rectangle {
            id: vpnRow
            required property var modelData
            readonly property bool isBusy: NetworkService.vpnBusyName === modelData.name
            Layout.fillWidth: true
            implicitHeight: 24
            radius: Theme.corner(6)
            clip: true
            color: modelData.active ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.12) : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.54)
            border.width: 1
            border.color: modelData.active ? Theme.nominal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
            InkPointerReaction { z: 0; radius: Theme.corner(6); selected: vpnRow.modelData.active; accent: Theme.nominal; showRail: vpnRow.modelData.active }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6; anchors.rightMargin: 6
                spacing: 6
                BentoLabel { text: vpnRow.modelData.type; color: vpnRow.modelData.active ? Theme.nominal : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                BentoLabel { Layout.fillWidth: true; text: vpnRow.modelData.name; color: vpnRow.modelData.active ? Theme.nominal : Theme.text }
                BentoLabel {
                    text: vpnRow.isBusy ? "..." : (vpnRow.modelData.active ? "ON" : "OFF")
                    color: vpnRow.isBusy ? Theme.signal : (vpnRow.modelData.active ? Theme.nominal : Theme.textSecondary)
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
