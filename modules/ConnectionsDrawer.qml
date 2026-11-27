pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components

// ConnectionsDrawer — Wi-Fi scanner/connector, Bluetooth paired devices, and VPN toggles.
// Inherits geometry from the bar's AdaptiveContainer; closes on outside click via bar.connOpen = false.
PopupWindow {
    id: pop

    required property var bar
    readonly property real gap: 12
    readonly property bool cockpit: (ShellState.bar(bar.barId).shape || "") === "notch"
    readonly property string fault: {
        if (NetworkService.lastError.length > 0) return "[!] " + NetworkService.lastError
        if (!NetworkService.connected) return "[!] NET // OFFLINE — no active network link"
        return ""
    }

    property string pwTargetSsid: ""

    implicitWidth: 440
    implicitHeight: Math.min(640, box.height + gap)
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: Math.max(16, bar.width - implicitWidth - 24)
    anchor.rect.y: bar.implicitHeight - 4

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible
        onCleared: pop.bar.connOpen = false
    }

    Component.onCompleted: {
        NetworkService.refresh()
        if (NetworkService.wifiOn) NetworkService.scan()
    }

    component Label: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.7
    }

    component SectionHeader: RowLayout {
        id: sh
        property string title: ""
        property string meta: ""
        Layout.fillWidth: true
        Label { text: sh.title; color: Theme.signal; font.pixelSize: Theme.sizeXs }
        Item { Layout.fillWidth: true }
        Label { visible: sh.meta.length > 0; text: sh.meta; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
    }

    component SignalBars: Row {
        id: sb
        property int strength: 0               // 0..100
        property bool active: false
        spacing: 2
        height: 12
        Repeater {
            model: 4
            Rectangle {
                required property int index
                readonly property int threshold: (index + 1) * 22
                width: 3
                height: 3 + index * 3
                y: sb.height - height
                color: sb.strength >= threshold
                     ? (sb.active ? Theme.nominal : Theme.textSecondary)
                     : Theme.elevated
            }
        }
    }

    // 2px vermilion connector from bar to drawer
    Rectangle {
        x: Math.max(24, pop.width - 120)
        y: 0
        width: 2
        height: pop.gap
        color: Theme.signal
    }

    AdaptiveContainer {
        id: box
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: Math.min(620, col.implicitHeight + 36)
        chamfer: pop.cockpit ? 14 : 0
        borderMode: pop.cockpit ? "double-bevel" : "hairline"

        ColumnLayout {
            id: col
            x: 18; y: 18
            width: parent.width - 36
            spacing: 12

            // ── Header ──────────────────────────────────────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: pop.cockpit ? "NET.MATRIX // LINKS & RADIOS" : "CONNECTIONS"
                    font.pixelSize: pop.cockpit ? Theme.sizeSm : Theme.sizeMd
                }
                Item { Layout.fillWidth: true }
                Label {
                    text: NetworkService.connected ? ("NET // " + NetworkService.state.toUpperCase()) : "[!] OFFLINE"
                    color: NetworkService.connected ? Theme.nominal : Theme.warning
                    font.pixelSize: Theme.sizeXs
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // ── Master Radio Toggles + Scan Action ──────────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                TacticalToggle {
                    Layout.fillWidth: true
                    label: "WIFI"
                    checked: NetworkService.wifiOn
                    onToggled: (on) => {
                        pop.pwTargetSsid = ""
                        NetworkService.setWifi(on)
                    }
                }

                TacticalToggle {
                    Layout.fillWidth: true
                    label: "BT"
                    checked: NetworkService.btOn
                    onToggled: (on) => NetworkService.setBt(on)
                }

                Rectangle {
                    implicitWidth: 74
                    implicitHeight: 30
                    radius: 1
                    color: scanMouse.containsMouse ? Theme.surface : Theme.base
                    border.width: 1
                    border.color: NetworkService.scanning ? Theme.signal : Theme.hairline

                    Label {
                        anchors.centerIn: parent
                        text: NetworkService.scanning ? "SCAN..." : "SCAN"
                        color: NetworkService.scanning ? Theme.signal : Theme.text
                        font.pixelSize: Theme.sizeXs
                    }

                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: NetworkService.wifiOn && !NetworkService.scanning
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: NetworkService.scan()
                    }
                }
            }

            // ── Wi-Fi Networks ──────────────────────────────────────────────────────────────────────
            SectionHeader {
                title: "01 // WI-FI NETWORKS"
                meta: NetworkService.wifiOn ? (NetworkService.networks.length + " FOUND") : "RADIO OFF"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: NetworkService.wifiOn
                              ? Math.min(220, Math.max(44, wifiListCol.implicitHeight + 8))
                              : 36

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                CornerBrackets {
                    visible: pop.cockpit
                    anchors.fill: parent
                    bracketSize: 6
                    strokeWidth: 1
                    chamfer: 0
                }

                Label {
                    visible: !NetworkService.wifiOn || NetworkService.networks.length === 0
                    anchors.centerIn: parent
                    text: !NetworkService.wifiOn
                        ? "WI-FI DISABLED"
                        : (NetworkService.scanning ? "SCANNING SPECTRUM..." : "NO NETWORKS DETECTED")
                    color: Theme.muted
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Medium
                }

                Flickable {
                    visible: NetworkService.wifiOn && NetworkService.networks.length > 0
                    anchors.fill: parent
                    anchors.margins: 4
                    contentHeight: wifiListCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: wifiListCol
                        width: parent.width
                        spacing: 3

                        Repeater {
                            model: NetworkService.networks

                            Column {
                                id: netEntry
                                required property var modelData
                                required property int index
                                readonly property bool isPromptOpen: pop.pwTargetSsid === modelData.ssid
                                readonly property bool isBusy: NetworkService.connectingSsid === modelData.ssid
                                width: wifiListCol.width
                                spacing: 4

                                Rectangle {
                                    width: parent.width
                                    height: 30
                                    color: netEntry.modelData.active
                                         ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                                         : (netMouse.containsMouse ? Theme.surface : "transparent")
                                    border.width: netEntry.modelData.active || netEntry.isPromptOpen ? 1 : 0
                                    border.color: netEntry.modelData.active ? Theme.nominal : Theme.signal

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        SignalBars {
                                            strength: netEntry.modelData.signal
                                            active: netEntry.modelData.active
                                            Layout.alignment: Qt.AlignVCenter
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: netEntry.modelData.ssid
                                            color: netEntry.modelData.active ? Theme.nominal : Theme.text
                                            font.pixelSize: Theme.sizeSm
                                            font.weight: netEntry.modelData.active ? Font.Bold : Font.Medium
                                        }

                                        Label {
                                            visible: netEntry.modelData.secured && !netEntry.modelData.active
                                            text: netEntry.modelData.saved ? "SAVED" : "LOCK"
                                            color: Theme.muted
                                            font.pixelSize: Theme.sizeXs
                                            font.weight: Font.Medium
                                        }

                                        Label {
                                            text: netEntry.isBusy
                                                ? "..."
                                                : (netEntry.modelData.active ? "CONNECTED" : (netEntry.modelData.signal + "%"))
                                            color: netEntry.isBusy
                                                 ? Theme.signal
                                                 : (netEntry.modelData.active ? Theme.nominal : Theme.muted)
                                            font.pixelSize: Theme.sizeXs
                                        }
                                    }

                                    MouseArea {
                                        id: netMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const n = netEntry.modelData
                                            if (n.active) {
                                                pop.pwTargetSsid = ""
                                                NetworkService.disconnectWifi()
                                            } else if (n.secured && !n.saved) {
                                                pop.pwTargetSsid = (pop.pwTargetSsid === n.ssid) ? "" : n.ssid
                                            } else {
                                                pop.pwTargetSsid = ""
                                                NetworkService.connect(n.ssid, "")
                                            }
                                        }
                                    }
                                }

                                // Inline password prompt for secured, unsaved networks
                                Rectangle {
                                    visible: netEntry.isPromptOpen
                                    width: parent.width
                                    height: 32
                                    color: Theme.surface
                                    border.width: 1
                                    border.color: Theme.signal

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 4
                                        spacing: 6

                                        TextInput {
                                            id: pwInput
                                            Layout.fillWidth: true
                                            color: Theme.text
                                            selectionColor: Theme.signal
                                            selectedTextColor: Theme.base
                                            font.family: Theme.font
                                            font.pixelSize: Theme.sizeSm
                                            echoMode: TextInput.Password
                                            clip: true
                                            focus: netEntry.isPromptOpen
                                            onVisibleChanged: {
                                                if (visible) { text = ""; forceActiveFocus() }
                                            }
                                            Keys.onReturnPressed: {
                                                if (text.length > 0) {
                                                    const pw = text
                                                    pop.pwTargetSsid = ""
                                                    NetworkService.connect(netEntry.modelData.ssid, pw)
                                                }
                                            }
                                            Keys.onEscapePressed: pop.pwTargetSsid = ""

                                            Text {
                                                visible: pwInput.text.length === 0
                                                text: "PASSPHRASE..."
                                                color: Theme.muted
                                                font.family: Theme.font
                                                font.pixelSize: Theme.sizeXs
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 64
                                            implicitHeight: 22
                                            color: Theme.signal
                                            Label { anchors.centerIn: parent; text: "JOIN"; color: Theme.base; font.pixelSize: Theme.sizeXs }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (pwInput.text.length > 0) {
                                                        const pw = pwInput.text
                                                        pop.pwTargetSsid = ""
                                                        NetworkService.connect(netEntry.modelData.ssid, pw)
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: 22
                                            implicitHeight: 22
                                            color: "transparent"
                                            border.width: 1
                                            border.color: Theme.hairline
                                            Label { anchors.centerIn: parent; text: "✕"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: pop.pwTargetSsid = ""
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── Bluetooth Paired Devices ────────────────────────────────────────────────────────────
            SectionHeader {
                title: "02 // BLUETOOTH PAIRED"
                meta: NetworkService.btOn ? (NetworkService.btDevices.length + " PAIRED") : "RADIO OFF"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: NetworkService.btOn && NetworkService.btDevices.length > 0
                              ? Math.min(132, btListCol.implicitHeight + 8)
                              : 34

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                Label {
                    visible: !NetworkService.btOn || NetworkService.btDevices.length === 0
                    anchors.centerIn: parent
                    text: !NetworkService.btOn ? "BLUETOOTH POWERED OFF" : "NO PAIRED DEVICES"
                    color: Theme.muted
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Medium
                }

                Flickable {
                    visible: NetworkService.btOn && NetworkService.btDevices.length > 0
                    anchors.fill: parent
                    anchors.margins: 4
                    contentHeight: btListCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: btListCol
                        width: parent.width
                        spacing: 3

                        Repeater {
                            model: NetworkService.btDevices

                            Rectangle {
                                id: btRow
                                required property var modelData
                                readonly property bool isBusy: NetworkService.btBusyMac === modelData.mac
                                width: btListCol.width
                                height: 28
                                color: modelData.connected
                                     ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                                     : (btMouse.containsMouse ? Theme.surface : "transparent")
                                border.width: modelData.connected ? 1 : 0
                                border.color: Theme.nominal

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        color: btRow.modelData.connected ? Theme.nominal : Theme.elevated
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: btRow.modelData.name
                                        color: btRow.modelData.connected ? Theme.nominal : Theme.text
                                        font.weight: btRow.modelData.connected ? Font.Bold : Font.Medium
                                    }

                                    Label {
                                        text: btRow.isBusy ? "..." : (btRow.modelData.connected ? "LINKED" : "CONNECT")
                                        color: btRow.isBusy
                                             ? Theme.signal
                                             : (btRow.modelData.connected ? Theme.nominal : Theme.muted)
                                        font.pixelSize: Theme.sizeXs
                                    }
                                }

                                MouseArea {
                                    id: btMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !btRow.isBusy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: btRow.modelData.connected
                                             ? NetworkService.btDisconnect(btRow.modelData.mac)
                                             : NetworkService.btConnect(btRow.modelData.mac)
                                }
                            }
                        }
                    }
                }
            }

            // ── VPN Tunnels (only shown if nmcli has configured VPN/WireGuard profiles) ─────────────
            SectionHeader {
                visible: NetworkService.vpns.length > 0
                title: "03 // VPN TUNNELS"
                meta: NetworkService.vpns.length + " PROFILES"
            }

            Column {
                visible: NetworkService.vpns.length > 0
                Layout.fillWidth: true
                spacing: 3

                Repeater {
                    model: NetworkService.vpns

                    Rectangle {
                        id: vpnRow
                        required property var modelData
                        readonly property bool isBusy: NetworkService.vpnBusyName === modelData.name
                        width: parent.width
                        height: 28
                        color: modelData.active
                             ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                             : (vpnMouse.containsMouse ? Theme.surface : Theme.base)
                        border.width: 1
                        border.color: modelData.active ? Theme.nominal : Theme.hairline

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Label {
                                text: vpnRow.modelData.type
                                color: vpnRow.modelData.active ? Theme.nominal : Theme.muted
                                font.pixelSize: Theme.sizeXs
                            }

                            Label {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: vpnRow.modelData.name
                                color: vpnRow.modelData.active ? Theme.nominal : Theme.text
                            }

                            Label {
                                text: vpnRow.isBusy ? "..." : (vpnRow.modelData.active ? "ACTIVE" : "OFF")
                                color: vpnRow.isBusy
                                     ? Theme.signal
                                     : (vpnRow.modelData.active ? Theme.nominal : Theme.muted)
                                font.pixelSize: Theme.sizeXs
                            }
                        }

                        MouseArea {
                            id: vpnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !vpnRow.isBusy
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkService.vpnToggle(vpnRow.modelData.name, vpnRow.modelData.active)
                        }
                    }
                }
            }

            // ── Amber Fault Banner (ONLY on real fault — amber + stripes + [!]) ─────────────────────
            Rectangle {
                visible: pop.fault.length > 0
                Layout.fillWidth: true
                implicitHeight: 28
                color: "transparent"
                border.width: 1
                border.color: Theme.warning

                HazardBar {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 56
                    height: 10
                    variant: "warning"
                }

                Label {
                    x: 72
                    width: parent.width - 80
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
