pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.connections
import qs.modules.island
import qs.modules.mixer
import qs.modules.bento.cards
import "BentoLogic.js" as BentoLogic

// BentoViews — the three detail faces the panel slides to: Wi-Fi (+ VPN), Bluetooth, audio.
// Each reuses the list the old drawer used and holds scan demand only while it shows.
QtObject {
    id: views
    required property var panel

    property Component agenda: Component { BentoAgenda { panel: views.panel } }
    property Component power: Component { BentoPower {} }
    property Component media: Component { MediaCard { panel: views.panel } }

    property Component wifi: Component {
        ColumnLayout {
            id: wifiFace
            // QA hook: has* flags are read by the external Bento QA harness. Keep.
            readonly property bool hasList: true
            spacing: Theme.spaceSm
            NetDemand { scan: true }
            Component.onCompleted: { NetworkService.refresh(); if (NetworkService.wifiOn) NetworkService.scan() }
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm
                TacticalToggle {
                    settingsRow: true; Layout.fillWidth: true
                    label: NetworkService.wifiRadioBusy ? qsTr("WORKING") : qsTr("WI-FI")
                    enabled: !NetworkService.wifiRadioBusy
                    checked: NetworkService.wifiOn
                    onToggled: on => { views.panel.pwTargetSsid = ""; NetworkService.setWifi(on); views.panel.changed() }
                }
                Rectangle {
                    implicitWidth: 56; implicitHeight: 22
                    color: scanHit.containsMouse ? Theme.surface : Theme.base
                    border.width: 1
                    border.color: NetworkService.scanning ? Theme.signal : Theme.hairline
                    opacity: scanHit.enabled ? 1 : 0.5
                    BentoLabel { anchors.centerIn: parent; text: NetworkService.scanning ? "SCAN…" : "SCAN"; color: NetworkService.scanning ? Theme.signalInk : Theme.text; font.pixelSize: Theme.sizeMd }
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
            BentoFault { message: NetworkService.wifiRadioError }
            ConnSectionHeader { title: "NETWORKS"; meta: BentoLogic.wifiMeta(NetworkService.wifiOn, NetworkService.networks.length) }
            ConnWifiList { drawer: views.panel; Layout.fillWidth: true }
            BentoVpnList { Layout.fillWidth: true }
            BentoFault { message: NetworkService.vpnActionError }
        }
    }

    property Component bt: Component {
        ColumnLayout {
            // QA hook: has* flags are read by the external Bento QA harness. Keep.
            readonly property bool hasList: true
            spacing: Theme.spaceSm
            NetDemand { scan: true }
            Component.onCompleted: NetworkService.refresh()
            TacticalToggle {
                settingsRow: true; Layout.fillWidth: true
                label: NetworkService.btRadioBusy ? qsTr("WORKING") : qsTr("BLUETOOTH")
                enabled: NetworkService.btAvailable && !NetworkService.btRadioBusy
                checked: NetworkService.btOn
                onToggled: on => { NetworkService.setBt(on); views.panel.changed() }
            }
            BentoFault { message: NetworkService.btRadioError }
            RowLayout {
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
                    onActivated: NetworkService.scanBt()
                }
            }
            ConnLabel {
                visible: NetworkService.btBusyMac !== ""
                text: qsTr("WAITING — CONFIRM ON THE DEVICE")
                color: Theme.signalInk
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Medium
                Layout.fillWidth: true
            }
            BentoFault { message: NetworkService.btDeviceError }
            ConnBtList { visible: NetworkService.btAvailable; Layout.fillWidth: true }
            BentoLabel {
                visible: !NetworkService.btAvailable
                text: qsTr("No Bluetooth adapter available")
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeMd
                Layout.fillWidth: true
            }
        }
    }

    property Component audio: Component {
        ColumnLayout {
            // QA hook: has* flags are read by the external Bento QA harness. Keep.
            readonly property bool hasMaster: true
            readonly property bool hasMute: true
            readonly property bool hasStreams: true
            readonly property bool hasOutputs: true
            spacing: Theme.spaceSm
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceMd
                ParametricSlider {
                    settingsRow: true; Layout.fillWidth: true
                    label: "VOL // MASTER"
                    value: AudioService.volume; to: 1
                    striped: views.panel.cockpit
                    onMoved: v => AudioService.setVolume(v)
                }
                TacticalToggle {
                    settingsRow: true
                    label: "OUT"; labelOff: "MUT"
                    checked: !AudioService.muted
                    onToggled: () => { AudioService.toggleMute(); views.panel.changed() }
                }
            }
            RowLayout {
                readonly property string fault: BentoLogic.audioFault(!!AudioService.sink)
                Layout.fillWidth: true
                visible: fault.length > 0
                spacing: Theme.spaceSm
                HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
                BentoLabel { Layout.fillWidth: true; text: parent.fault; color: Theme.warningInk }
            }
            MixerSectionHeader { title: "APPS"; meta: AudioService.streams.length + " STREAMS" }
            MixerStreamList { drawer: views.panel; Layout.fillWidth: true }
            BentoSinkList { Layout.fillWidth: true }
            BentoSinkList { input: true; Layout.fillWidth: true }
            BentoMicMeter { Layout.fillWidth: true }
        }
    }
}
