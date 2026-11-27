pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components

// ConnectionsDrawer — compact Wi-Fi, Bluetooth paired devices, and VPN drawer (<= 360px wide).
// Inherits geometry from the bar's AdaptiveContainer; closes via bar.connOpen = false.
PopupWindow {
    id: pop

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

    component Label: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.5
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
        spacing: 1
        height: 9
        Repeater {
            model: 4
            Rectangle {
                required property int index
                readonly property int threshold: (index + 1) * 22
                width: 2
                height: 3 + index * 2
                y: sb.height - height
                color: sb.strength >= threshold
                     ? (sb.active ? Theme.nominal : Theme.textSecondary)
                     : Theme.elevated
            }
        }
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
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: Math.min(520, col.implicitHeight + 24)
        chamfer: pop.cockpit ? 10 : 0
        borderMode: pop.cockpit ? "double-bevel" : "hairline"

        ColumnLayout {
            id: col
            x: 12; y: 12
            width: parent.width - 24
            spacing: 7

            // Header
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: pop.cockpit ? "NET.MATRIX // RADIOS" : "CONNECTIONS"
                    font.pixelSize: Theme.sizeMd
                }
                Item { Layout.fillWidth: true }
                Label {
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
                    implicitWidth: 56
                    implicitHeight: 22
                    color: scanMouse.containsMouse ? Theme.surface : Theme.base
                    border.width: 1
                    border.color: NetworkService.scanning ? Theme.signal : Theme.hairline

                    Label {
                        anchors.centerIn: parent
                        text: NetworkService.scanning ? "SCAN.." : "SCAN"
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

            // Wi-Fi networks
            SectionHeader {
                title: "01 // WI-FI"
                meta: NetworkService.wifiOn ? (NetworkService.networks.length + " FOUND") : "OFF"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: NetworkService.wifiOn
                              ? Math.min(184, Math.max(32, wifiListCol.implicitHeight + 6))
                              : 28

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                CornerBrackets {
                    visible: pop.cockpit
                    anchors.fill: parent
                    bracketSize: 5
                    strokeWidth: 1
                    chamfer: 0
                }

                Label {
                    visible: !NetworkService.wifiOn || NetworkService.networks.length === 0
                    anchors.centerIn: parent
                    text: !NetworkService.wifiOn
                        ? "WI-FI DISABLED"
                        : (NetworkService.scanning ? "SCANNING..." : "NO NETWORKS")
                    color: Theme.muted
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Medium
                }

                Flickable {
                    visible: NetworkService.wifiOn && NetworkService.networks.length > 0
                    anchors.fill: parent
                    anchors.margins: 3
                    contentHeight: wifiListCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: wifiListCol
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: NetworkService.networks

                            Column {
                                id: netEntry
                                required property var modelData
                                required property int index
                                readonly property bool isPromptOpen: pop.pwTargetSsid === modelData.ssid
                                readonly property bool isBusy: NetworkService.connectingSsid === modelData.ssid
                                width: wifiListCol.width
                                spacing: 2

                                Rectangle {
                                    width: parent.width
                                    height: 24
                                    color: netEntry.modelData.active
                                         ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                                         : (netMouse.containsMouse ? Theme.surface : "transparent")
                                    border.width: netEntry.modelData.active || netEntry.isPromptOpen ? 1 : 0
                                    border.color: netEntry.modelData.active ? Theme.nominal : Theme.signal

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        spacing: 6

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
                                                : (netEntry.modelData.active ? "LINKED" : (netEntry.modelData.signal + "%"))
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

                                // Inline password prompt
                                Rectangle {
                                    visible: netEntry.isPromptOpen
                                    width: parent.width
                                    height: 26
                                    color: Theme.surface
                                    border.width: 1
                                    border.color: Theme.signal

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 3
                                        spacing: 4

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
                                            implicitWidth: 48
                                            implicitHeight: 18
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
                                            implicitWidth: 18
                                            implicitHeight: 18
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

            // Bluetooth paired devices
            SectionHeader {
                title: "02 // BLUETOOTH"
                meta: NetworkService.btOn ? (NetworkService.btDevices.length + " PAIRED") : "OFF"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: NetworkService.btOn && NetworkService.btDevices.length > 0
                              ? Math.min(108, btListCol.implicitHeight + 6)
                              : 28

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                Label {
                    visible: !NetworkService.btOn || NetworkService.btDevices.length === 0
                    anchors.centerIn: parent
                    text: !NetworkService.btOn ? "BLUETOOTH OFF" : "NO PAIRED DEVICES"
                    color: Theme.muted
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Medium
                }

                Flickable {
                    visible: NetworkService.btOn && NetworkService.btDevices.length > 0
                    anchors.fill: parent
                    anchors.margins: 3
                    contentHeight: btListCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: btListCol
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: NetworkService.btDevices

                            Rectangle {
                                id: btRow
                                required property var modelData
                                readonly property bool isBusy: NetworkService.btBusyMac === modelData.mac
                                width: btListCol.width
                                height: 24
                                color: modelData.connected
                                     ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                                     : (btMouse.containsMouse ? Theme.surface : "transparent")
                                border.width: modelData.connected ? 1 : 0
                                border.color: Theme.nominal

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 6

                                    Rectangle {
                                        width: 5; height: 5; radius: 2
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
                                        text: btRow.isBusy ? "..." : (btRow.modelData.connected ? "LINKED" : "CONN")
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

            // VPN tunnels (only if present)
            SectionHeader {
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
                                text: vpnRow.isBusy ? "..." : (vpnRow.modelData.active ? "ON" : "OFF")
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

                Label {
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
