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
    property string pwTargetSsid: ""
    readonly property string title: qsTr("NETWORK")
    readonly property string meta: !NetworkService.connected ? "[!] " + qsTr("OFFLINE")
                                 : NetworkService.state === "limited" ? "[!] " + qsTr("LIMITED")
                                 : qsTr("CONNECTED")
    readonly property color metaColor: !NetworkService.connected || NetworkService.state === "limited"
                                     ? Theme.warning : Theme.nominal
    signal changed()

    onActiveChanged: if (active) {
        NetworkService.refresh()
        if (NetworkService.wifiOn) NetworkService.scan()
    } else {
        pwTargetSsid = ""
    }
    onPwTargetSsidChanged: if (pwTargetSsid !== "" && root.popouts && root.popouts.pin) root.popouts.pin()
    Component.onCompleted: if (active) {
        NetworkService.refresh()
        if (NetworkService.wifiOn) NetworkService.scan()
    }
    spacing: 7

    NetDemand { scan: root.active }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        TacticalToggle {
            settingsRow: true
            Layout.fillWidth: true
            label: NetworkService.wifiRadioBusy ? qsTr("WORKING") : qsTr("WI-FI")
            enabled: !NetworkService.wifiRadioBusy
            checked: NetworkService.wifiOn
            onToggled: on => { root.pwTargetSsid = ""; NetworkService.setWifi(on) }
        }
        Rectangle {
            implicitWidth: 56
            implicitHeight: 22
            color: scanHit.containsMouse ? Theme.surface : Theme.base
            border.width: 1
            border.color: scanHit.activeFocus ? Theme.signal : Theme.hairline
            opacity: scanHit.enabled ? 1 : 0.5
            BentoLabel {
                anchors.centerIn: parent
                text: NetworkService.scanning ? "SCAN…" : "SCAN"
                color: NetworkService.scanning ? Theme.textSecondary : Theme.text
                font.pixelSize: Theme.sizeMd
            }
            PanelAction {
                id: scanHit
                label: qsTr("Scan networks")
                anchors.fill: parent
                hoverEnabled: true
                enabled: NetworkService.wifiOn && !NetworkService.scanning
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onActivated: NetworkService.scan()
            }
        }
    }

    BentoFault { message: NetworkService.wifiRadioError; Layout.fillWidth: true }
    ConnSectionHeader { title: "NETWORKS"; meta: BentoLogic.wifiMeta(NetworkService.wifiOn, NetworkService.networks.length) }
    ConnWifiList { drawer: root; Layout.fillWidth: true }
    BentoVpnList { Layout.fillWidth: true }
    BentoFault { message: NetworkService.vpnActionError; Layout.fillWidth: true }

    Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true; Layout.topMargin: 2 }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: NetworkService.btRadioBusy ? qsTr("WORKING") : qsTr("BLUETOOTH")
        enabled: NetworkService.btAvailable && !NetworkService.btRadioBusy
        checked: NetworkService.btOn
        onToggled: on => NetworkService.setBt(on)
    }
    BentoFault { message: NetworkService.btRadioError; Layout.fillWidth: true }
    ConnSectionHeader { visible: NetworkService.btAvailable; title: "DEVICES"; meta: NetworkService.btDevices.length + " PAIRED" }
    ConnBtList { visible: NetworkService.btAvailable; Layout.fillWidth: true }
    BentoLabel {
        visible: !NetworkService.btAvailable
        text: qsTr("No Bluetooth adapter available")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeMd
        Layout.fillWidth: true
    }
    BentoFault { message: NetworkService.btDeviceError; Layout.fillWidth: true }
}
