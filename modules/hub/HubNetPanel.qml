pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.connections
import qs.modules.bento

// HubNetPanel — the Control Hub's Wi-Fi panel (Ui.controlHubView "wifi"): radio toggle, scan, the network list
// (modules/connections/ConnWifiList, reused as-is) and VPN profiles. Host contract for ConnWifiList: this item is its
// `drawer` and owns pwTargetSsid (the row whose password prompt is open). Holds scan demand while it exists.
HubSection {
    id: net
    required property var host
    readonly property string panelKind: "wifi"
    property string pwTargetSsid: ""
    signal changed()

    faultline: net.host.faultline
    title: qsTr("Wi-Fi")

    NetDemand { scan: net.visible }
    Component.onCompleted: { NetworkService.refresh(); if (NetworkService.wifiOn) NetworkService.scan() }

    headerRight: HubButton {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: NetworkService.scanning ? qsTr("Scanning…") : qsTr("Scan")
        label: qsTr("Scan for Wi-Fi networks")
        mono: true
        pixelSize: Theme.sizeMd
        enabled: NetworkService.wifiOn && !NetworkService.scanning
        onClicked: NetworkService.scan()
    }

    Item { width: 1; height: 6 }
    HubToggle {
        width: parent.width
        icon: "wifi"
        title: qsTr("Wi-Fi")
        on: NetworkService.wifiOn
        sub: NetworkService.wifiRadioBusy ? qsTr("Working…")
           : NetworkService.wifiOn ? (NetworkService.ssid || qsTr("On · not linked")) : qsTr("Off")
        enabled: !NetworkService.wifiRadioBusy
        onToggled: { net.pwTargetSsid = ""; NetworkService.setWifi(!NetworkService.wifiOn) }
    }
    HubFault { width: parent.width; message: NetworkService.wifiRadioError }
    Item { width: 1; height: 10 }
    ConnSectionHeader {
        width: parent.width
        title: qsTr("NETWORKS")
        meta: NetworkService.wifiOn ? qsTr("%1 FOUND").arg(NetworkService.networks.length) : qsTr("OFF")
    }
    Item { width: 1; height: 4 }
    ConnWifiList { width: parent.width; drawer: net }
    Item { width: 1; height: 10 }
    BentoVpnList { width: parent.width }
    HubFault { width: parent.width; message: NetworkService.vpnActionError }
}
