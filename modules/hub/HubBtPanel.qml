pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.connections

// HubBtPanel — the Control Hub's Bluetooth panel (Ui.controlHubView "bt"): radio toggle and the paired-device list
// (modules/connections/ConnBtList, reused as-is: connect / disconnect per row). Holds scan demand while it exists.
HubSection {
    id: bt
    required property var host
    readonly property string panelKind: "bt"

    faultline: bt.host.faultline
    title: qsTr("Bluetooth")

    NetDemand { scan: bt.visible }
    Component.onCompleted: NetworkService.refresh()

    Item { width: 1; height: 6 }
    HubToggle {
        width: parent.width
        icon: "bt"
        title: qsTr("Bluetooth")
        on: NetworkService.btOn
        sub: !NetworkService.btAvailable ? qsTr("Unavailable")
           : NetworkService.btRadioBusy ? qsTr("Working…")
           : NetworkService.btOn ? qsTr("On · %1 connected").arg(NetworkService.btDevices.filter(d => d.connected).length) : qsTr("Off")
        enabled: NetworkService.btAvailable && !NetworkService.btRadioBusy
        onToggled: NetworkService.setBt(!NetworkService.btOn)
    }
    HubFault { width: parent.width; message: NetworkService.btRadioError }
    Item { width: 1; height: 10 }
    ConnSectionHeader {
        width: parent.width
        title: qsTr("DEVICES")
        meta: qsTr("%1 PAIRED · %2 NEARBY").arg(NetworkService.btDevices.length).arg(NetworkService.btNearby.length)
    }
    HubButton {
        width: parent.width
        text: NetworkService.btScanning ? qsTr("SCANNING…") : qsTr("SCAN FOR DEVICES")
        enabled: NetworkService.btOn && !NetworkService.btScanning
        onClicked: NetworkService.scanBt()
    }
    HubText {
        width: parent.width
        visible: NetworkService.btBusyMac !== ""
        text: qsTr("WAITING — CONFIRM ON THE DEVICE")
        color: Theme.signal
        font.pixelSize: Theme.sizeXs
    }
    HubFault { width: parent.width; message: NetworkService.btDeviceError }
    Item { width: 1; height: 4 }
    ConnBtList { width: parent.width; visible: NetworkService.btAvailable }
    HubText {
        width: parent.width
        visible: !NetworkService.btAvailable
        text: qsTr("No Bluetooth adapter available")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeMd
    }
}
