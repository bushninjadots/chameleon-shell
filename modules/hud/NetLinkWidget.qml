import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// NetLinkWidget — compact HUD.02 // NET_&_SIGNAL (216px inner width → ~232x134 card).
Item {
    id: root
    NetDemand { rates: root.active; scan: root.active }

    property bool active: true
    property string accentName: ""
    property color accentColor: Theme.signal
    readonly property bool isAlert: !NetworkService.connected

    width: 216
    height: col.implicitHeight

    function fmtRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s"
        if (b >= 1024) return (b / 1024).toFixed(0) + " KB/s"
        return Math.round(b) + " B/s"
    }

    component Mono: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.4
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 4

        // Link status + HazardBar
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            HazardBar {
                width: 48
                height: 6
                stripeWidth: 4
                stripeGap: 4
                variant: NetworkService.connected ? (NetworkService.state === "limited" ? "warning" : "nominal") : "warning"
                intensity: NetworkService.connected ? 0.85 : 1.0
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: NetworkService.connected
                    ? ("LINK // " + NetworkService.state.toUpperCase())
                    : "[!] OFFLINE"
                color: NetworkService.connected
                     ? (NetworkService.state === "limited" ? Theme.warning : Theme.nominal)
                     : Theme.warning
                font.pixelSize: Theme.sizeXs
            }
        }

        // SSID
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Mono { text: "SSID"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Mono {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: NetworkService.ssid || "NO CARRIER"
                color: NetworkService.connected ? Theme.text : Theme.muted
                horizontalAlignment: Text.AlignRight
            }
        }

        // Compact TX / RX telemetry cells
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Item {
                Layout.fillWidth: true
                implicitHeight: 30
                Rectangle { anchors.fill: parent; color: Theme.base; border.width: 1; border.color: Theme.hairline }
                CornerBrackets { anchors.fill: parent; bracketSize: 5; strokeWidth: 1; chamfer: 0; color: Theme.hairline }
                Mono { x: 6; y: 4; text: "UP // TX"; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
                Mono { x: 6; y: 15; text: root.fmtRate(NetworkService.txRate); font.pixelSize: Theme.sizeMd }
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: 30
                Rectangle { anchors.fill: parent; color: Theme.base; border.width: 1; border.color: Theme.hairline }
                CornerBrackets { anchors.fill: parent; bracketSize: 5; strokeWidth: 1; chamfer: 0; color: Theme.hairline }
                Mono { x: 6; y: 4; text: "DOWN // RX"; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
                Mono { x: 6; y: 15; text: root.fmtRate(NetworkService.rxRate); color: root.accentName ? root.accentColor : Theme.nominal; font.pixelSize: Theme.sizeMd }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

        // Optional GeoBridge path hops line (shown ONLY when geo_daemon.py is running)
        RowLayout {
            visible: GeoBridge.available
            Layout.fillWidth: true
            spacing: 6
            Mono {
                text: "PATH // " + GeoBridge.hops.length + " HOPS"
                color: root.accentColor
                font.pixelSize: Theme.sizeXs
            }
            Mono {
                Layout.fillWidth: true
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignRight
                text: GeoBridge.place
                color: Theme.muted
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Medium
            }
        }

        // Radios summary
        RowLayout {
            Layout.fillWidth: true
            Mono {
                text: "WIFI " + (NetworkService.wifiOn ? "ON" : "OFF")
                color: NetworkService.wifiOn ? Theme.textSecondary : Theme.muted
                font.pixelSize: Theme.sizeXs
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: "BT " + (NetworkService.btOn ? (NetworkService.btConnected ? "LINK" : "ON") : "OFF")
                color: NetworkService.btConnected ? Theme.nominal : (NetworkService.btOn ? Theme.textSecondary : Theme.muted)
                font.pixelSize: Theme.sizeXs
            }
        }
    }
}
