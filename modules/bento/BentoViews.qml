pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.connections
import qs.modules.mixer
import "BentoLogic.js" as BentoLogic

// BentoViews — the three detail faces the panel slides to: Wi-Fi (+ VPN), Bluetooth, audio.
// Each reuses the list the old drawer used and holds scan demand only while it shows.
QtObject {
    id: views
    required property var panel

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
                    label: "WIFI"; checked: NetworkService.wifiOn
                    onToggled: on => { views.panel.pwTargetSsid = ""; NetworkService.setWifi(on); views.panel.changed() }
                }
                Rectangle {
                    implicitWidth: 56; implicitHeight: 22
                    color: scanHit.containsMouse ? Theme.surface : Theme.base
                    border.width: 1
                    border.color: NetworkService.scanning ? Theme.signal : Theme.hairline
                    opacity: scanHit.enabled ? 1 : 0.5
                    BentoLabel { anchors.centerIn: parent; text: NetworkService.scanning ? "SCAN.." : "SCAN"; color: NetworkService.scanning ? Theme.signal : Theme.text; font.pixelSize: Theme.sizeXs }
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
            ConnSectionHeader { title: "NETWORKS"; meta: BentoLogic.wifiMeta(NetworkService.wifiOn, NetworkService.networks.length) }
            ConnWifiList { drawer: views.panel; Layout.fillWidth: true }
            BentoVpnList { Layout.fillWidth: true }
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
                label: "BLUETOOTH"; checked: NetworkService.btOn
                onToggled: on => { NetworkService.setBt(on); views.panel.changed() }
            }
            ConnSectionHeader { title: "DEVICES"; meta: NetworkService.btDevices.length + " PAIRED" }
            ConnBtList { drawer: views.panel; Layout.fillWidth: true }
        }
    }

    property Component audio: Component {
        ColumnLayout {
            // QA hook: has* flags are read by the external Bento QA harness. Keep.
            readonly property bool hasMaster: true
            readonly property bool hasMute: true
            readonly property bool hasStreams: true
            readonly property bool hasOutputs: true
            spacing: 6
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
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
                spacing: 6
                HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
                BentoLabel { Layout.fillWidth: true; text: parent.fault; color: Theme.warning }
            }
            MixerSectionHeader { title: "APPS"; meta: AudioService.streams.length + " STREAMS" }
            MixerStreamList { drawer: views.panel; Layout.fillWidth: true }
            BentoSinkList { Layout.fillWidth: true }
        }
    }
}
