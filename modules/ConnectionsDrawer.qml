pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.connections

// ConnectionsDrawer — compact Wi-Fi, Bluetooth paired devices, and VPN drawer (<= 360px wide).
// Inherits geometry from the bar's AdaptiveContainer; closes via bar.connOpen = false.
PopupWindow {
    id: pop
    NetDemand { scan: true }               // loaded only while the drawer is open

    required property var bar
    readonly property real gap: 8
    readonly property bool cockpit: (ShellState.bar(bar.barId).shape || "") === "notch"
    readonly property string fault: {
        if (NetworkService.lastError.length > 0) return "[!] " + NetworkService.lastError
        if (!NetworkService.connected) return "[!] NET // OFFLINE — no active link"
        return ""
    }

    property string pwTargetSsid: ""

    implicitWidth: 360
    implicitHeight: Math.min(540, box.height + gap)
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: Math.round(Math.max(12, bar.width - implicitWidth - 16))
    anchor.rect.y: Math.round(bar.implicitHeight - 2)

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible
        onCleared: pop.bar.connOpen = false
    }

    Component.onCompleted: {
        NetworkService.refresh()
        if (NetworkService.wifiOn) NetworkService.scan()
    }

    // 1px vermilion connector
    Rectangle {
        x: Math.round(Math.max(20, pop.width - 96))
        y: 0
        width: 1
        height: pop.gap
        color: Theme.signal
    }

    AdaptiveContainer {
        id: box
        chassisProfile: "panel"
        focus: true
        Keys.onEscapePressed: pop.bar.connOpen = false
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: Math.min(520, col.implicitHeight + 24)
        radius: Math.min(inh("cornerRadius", 8), 8)
        chamfer: Math.min(inh("chamferSize", 0), 18)

        ColumnLayout {
            id: col
            x: 12; y: 12
            width: parent.width - 24
            spacing: 7

            // Header
            RowLayout {
                Layout.fillWidth: true
                ConnLabel {
                    text: pop.cockpit ? "NET.MATRIX // RADIOS" : "CONNECTIONS"
                    font.pixelSize: Theme.sizeMd
                }
                Item { Layout.fillWidth: true }
                ConnLabel {
                    text: NetworkService.connected ? ("NET // " + NetworkService.state.toUpperCase()) : "[!] OFFLINE"
                    color: NetworkService.connected ? Theme.nominal : Theme.warning
                    font.pixelSize: Theme.sizeXs
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // Master radio toggles + scan button
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                TacticalToggle {
                    settingsRow: true
                    Layout.fillWidth: true
                    label: "WIFI"
                    checked: NetworkService.wifiOn
                    onToggled: (on) => {
                        pop.pwTargetSsid = ""
                        NetworkService.setWifi(on)
                    }
                }

                TacticalToggle {
                    settingsRow: true
                    Layout.fillWidth: true
                    label: "BT"
                    checked: NetworkService.btOn
                    onToggled: (on) => NetworkService.setBt(on)
                }

                Rectangle {
                    implicitWidth: 56
                    implicitHeight: 22
                    color: scanMouse.containsMouse ? Theme.surface : Theme.base
                    border.width: 1
                    border.color: NetworkService.scanning ? Theme.signal : Theme.hairline

                    ConnLabel {
                        anchors.centerIn: parent
                        text: NetworkService.scanning ? "SCAN.." : "SCAN"
                        color: NetworkService.scanning ? Theme.signal : Theme.text
                        font.pixelSize: Theme.sizeXs
                    }

                    PanelAction {
                        label: qsTr("Scan networks")
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: NetworkService.wifiOn && !NetworkService.scanning
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onActivated: NetworkService.scan()
                    }
                }
            }

            // Wi-Fi networks
            ConnSectionHeader {
                title: "01 // WI-FI"
                meta: NetworkService.wifiOn ? (NetworkService.networks.length + " FOUND") : "OFF"
            }

            ConnWifiList { drawer: pop }

            // Bluetooth paired devices
            ConnSectionHeader {
                title: "02 // BLUETOOTH"
                meta: NetworkService.btOn ? (NetworkService.btDevices.length + " PAIRED") : "OFF"
            }

            ConnBtList { drawer: pop }

            // VPN tunnels (only if present)
            ConnSectionHeader {
                visible: NetworkService.vpns.length > 0
                title: "03 // VPN"
                meta: NetworkService.vpns.length + " PROFILES"
            }

            Column {
                visible: NetworkService.vpns.length > 0
                Layout.fillWidth: true
                spacing: 2

                Repeater {
                    model: NetworkService.vpns

                    Rectangle {
                        id: vpnRow
                        required property var modelData
                        readonly property bool isBusy: NetworkService.vpnBusyName === modelData.name
                        width: parent.width
                        height: 24
                        color: modelData.active
                             ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                             : (vpnMouse.containsMouse ? Theme.surface : Theme.base)
                        border.width: 1
                        border.color: modelData.active ? Theme.nominal : Theme.hairline

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 6

                            ConnLabel {
                                text: vpnRow.modelData.type
                                color: vpnRow.modelData.active ? Theme.nominal : Theme.textSecondary
                                font.pixelSize: Theme.sizeXs
                            }

                            ConnLabel {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: vpnRow.modelData.name
                                color: vpnRow.modelData.active ? Theme.nominal : Theme.text
                            }

                            ConnLabel {
                                text: vpnRow.isBusy ? "..." : (vpnRow.modelData.active ? "ON" : "OFF")
                                color: vpnRow.isBusy
                                     ? Theme.signal
                                     : (vpnRow.modelData.active ? Theme.nominal : Theme.textSecondary)
                                font.pixelSize: Theme.sizeXs
                            }
                        }

                        PanelAction {
                            label: vpnRow.modelData.active
                                   ? qsTr("Disable %1").arg(vpnRow.modelData.name)
                                   : qsTr("Enable %1").arg(vpnRow.modelData.name)
                            id: vpnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !vpnRow.isBusy
                            cursorShape: Qt.PointingHandCursor
                            onActivated: NetworkService.vpnToggle(vpnRow.modelData.name, vpnRow.modelData.active, vpnRow.modelData.uuid)
                        }
                    }
                }
            }

            // Amber fault banner (only on real fault)
            Rectangle {
                visible: pop.fault.length > 0
                Layout.fillWidth: true
                implicitHeight: 22
                color: "transparent"
                border.width: 1
                border.color: Theme.warning

                HazardBar {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 8
                    variant: "warning"
                }

                ConnLabel {
                    x: 52
                    width: parent.width - 58
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: pop.fault
                    color: Theme.warning
                    font.pixelSize: Theme.sizeXs
                }
            }
        }
    }
}
