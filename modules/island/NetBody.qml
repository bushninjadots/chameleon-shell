pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.connections
import qs.modules.bento
import "../bento/BentoLogic.js" as BentoLogic

// NetBody — shared body for Network/Bluetooth popout (BarPopoutStage & standalone NetPopup).
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 380
    readonly property string btBusyMac: NetworkService.btBusyMac
    property string pwTargetSsid: ""
    readonly property string title: qsTr("NETWORK")
    readonly property string meta: !NetworkService.connected ? "[!] " + qsTr("OFFLINE")
                                 : NetworkService.state === "limited" ? "[!] " + qsTr("LIMITED")
                                 : qsTr("CONNECTED")
    readonly property color metaColor: !NetworkService.connected || NetworkService.state === "limited"
                                     ? Theme.warning : Theme.nominal
    signal changed()
    spacing: 7

    onActiveChanged: if (active) {
        NetworkService.refresh()
        if (NetworkService.wifiOn) NetworkService.scan()
    } else {
        pwTargetSsid = ""
    }
    onPwTargetSsidChanged: if (pwTargetSsid !== "" && root.popouts && root.popouts.pin) root.popouts.pin()
    onBtBusyMacChanged: if (root.btBusyMac !== "" && root.popouts && root.popouts.pin) root.popouts.pin()
    Component.onCompleted: if (active) {
        NetworkService.refresh()
        if (NetworkService.wifiOn) NetworkService.scan()
    }

    NetDemand { scan: root.active }

    RowLayout {
        spacing: Theme.spaceSm
        Layout.fillWidth: true
        TacticalToggle {
            settingsRow: true
            label: NetworkService.wifiRadioBusy ? qsTr("WORKING") : qsTr("WI-FI")
            enabled: !NetworkService.wifiRadioBusy
            checked: NetworkService.wifiOn
            Layout.fillWidth: true
            onToggled: on => { root.pwTargetSsid = ""; NetworkService.setWifi(on) }
        }
        IslandButton {
            text: NetworkService.scanning ? qsTr("SCAN…") : qsTr("SCAN")
            label: qsTr("Scan networks")
            enabled: NetworkService.wifiOn && !NetworkService.scanning
            Layout.minimumWidth: 56
            onActivated: NetworkService.scan()
        }
    }

    BentoFault { message: NetworkService.wifiRadioError; Layout.fillWidth: true }
    ConnSectionHeader { title: "NETWORKS"; meta: BentoLogic.wifiMeta(NetworkService.wifiOn, NetworkService.networks.length) }
    ConnWifiList { drawer: root; Layout.fillWidth: true }
    BentoVpnList { Layout.fillWidth: true }
    BentoFault { message: NetworkService.vpnActionError; Layout.fillWidth: true }

    Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true; Layout.topMargin: Theme.spaceXxs }
    TacticalToggle {
        settingsRow: true
        label: NetworkService.btRadioBusy ? qsTr("WORKING") : qsTr("BLUETOOTH")
        enabled: NetworkService.btAvailable && !NetworkService.btRadioBusy
        checked: NetworkService.btOn
        Layout.fillWidth: true
        onToggled: on => NetworkService.setBt(on)
    }
    BentoFault { message: NetworkService.btRadioError; Layout.fillWidth: true }
    RowLayout {
        visible: NetworkService.btAvailable
        Layout.fillWidth: true
        spacing: Theme.spaceSm
        ConnSectionHeader {
            Layout.fillWidth: true
            title: "DEVICES"
            meta: NetworkService.btDevices.length + " PAIRED · " + NetworkService.btNearby.length + " NEARBY"
        }
        IslandButton {
            text: NetworkService.btScanning ? qsTr("SCAN…") : qsTr("SCAN")
            label: qsTr("Find nearby Bluetooth devices")
            enabled: NetworkService.btOn && !NetworkService.btScanning
            Layout.minimumWidth: 50
            onActivated: { if (root.popouts && root.popouts.pin) root.popouts.pin(); NetworkService.scanBt() }
        }
    }
    ConnLabel {
        visible: NetworkService.btBusyMac !== ""
        text: NetworkService.btBusyMac !== "" ? qsTr("WAITING — CONFIRM ON THE DEVICE") : ""
        color: Theme.signalInk
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
        Layout.fillWidth: true
    }
    BentoFault { message: NetworkService.btDeviceError; Layout.fillWidth: true }
    ConnBtList { visible: NetworkService.btAvailable; Layout.fillWidth: true }
    BentoLabel {
        visible: !NetworkService.btAvailable
        text: qsTr("No Bluetooth adapter available")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeMd
        Layout.fillWidth: true
    }
}
