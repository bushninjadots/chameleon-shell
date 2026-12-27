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
    property Component media: Component { MediaCard { panel: views.panel; page: true } }

    property Component wifi: Component {
        ColumnLayout {
            id: wifiFace
            // QA hook: has* flags are read by the external Bento QA harness. Keep.
            readonly property bool hasList: true
            spacing: 6
            NetDemand { scan: true }
            Component.onCompleted: { NetworkService.refresh(); if (NetworkService.wifiOn) NetworkService.scan() }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                TacticalToggle {
                    settingsRow: true; Layout.fillWidth: true
                    label: NetworkService.wifiRadioBusy ? qsTr("WORKING") : qsTr("WI-FI")
                    enabled: !NetworkService.wifiRadioBusy
                    checked: NetworkService.wifiOn
                    onToggled: on => { views.panel.pwTargetSsid = ""; NetworkService.setWifi(on); views.panel.changed() }
                }
                BentoPillChip {
                    compact: true
                    text: NetworkService.scanning ? qsTr("SCAN…") : qsTr("SCAN")
                    label: qsTr("Scan networks")
                    active: NetworkService.scanning
                    enabled: NetworkService.wifiOn && !NetworkService.scanning
                    onActivated: NetworkService.scan()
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
            spacing: 6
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
                spacing: 6
                ConnSectionHeader {
                    Layout.fillWidth: true
                    title: "DEVICES"
                    meta: NetworkService.btDevices.length + " PAIRED · " + NetworkService.btNearby.length + " NEARBY"
                }
                IslandButton {
                    visible: NetworkService.btAvailable && !btList.emptyScanVisible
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
                color: Theme.signal
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Medium
                Layout.fillWidth: true
            }
            BentoFault { message: NetworkService.btDeviceError }
            ConnBtList { id: btList; scanInEmptyState: true; visible: NetworkService.btAvailable; Layout.fillWidth: true }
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
            id: audioFace
            readonly property bool outputAvailable: !!AudioService.sink?.audio
            // QA hook: has* flags are read by the external Bento QA harness. Keep.
            readonly property bool hasMaster: true
            readonly property bool hasMute: true
            readonly property bool hasStreams: true
            readonly property bool hasOutputs: true
            spacing: 6
            RowLayout {
                readonly property string fault: BentoLogic.audioFault(audioFace.outputAvailable)
                Layout.fillWidth: true
                visible: fault.length > 0
                spacing: 6
                HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
                BentoLabel { Layout.fillWidth: true; text: parent.fault; color: Theme.warning }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ParametricSlider {
                    settingsRow: true; Layout.fillWidth: true
                    enabled: audioFace.outputAvailable
                    label: "VOL // MASTER"
                    value: AudioService.volume; to: 1
                    striped: views.panel.cockpit
                    onMoved: v => AudioService.setVolume(v)
                }
                TacticalToggle {
                    settingsRow: true
                    enabled: audioFace.outputAvailable
                    label: "SOUND"
                    labelOff: audioFace.outputAvailable ? "OFF" : ""
                    checked: audioFace.outputAvailable && !AudioService.muted
                    onToggled: () => { AudioService.toggleMute(); views.panel.changed() }
                }
            }
            BentoSinkList { Layout.fillWidth: true }
            MixerSectionHeader { title: "APPS"; meta: AudioService.streams.length + " STREAMS" }
            MixerStreamList { drawer: views.panel; Layout.fillWidth: true }
            BentoSinkList { input: true; Layout.fillWidth: true }
            BentoMicMeter { Layout.fillWidth: true }
        }
    }
}
