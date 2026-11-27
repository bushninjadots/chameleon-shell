import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// NetLinkWidget — HUD.02 // NET_&_SIGNAL: live TX/RX throughput, SSID, Bluetooth, and HazardBar link status.
Item {
    id: root

    property bool active: true
    readonly property bool isAlert: !NetworkService.connected

    width: 276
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
        font.letterSpacing: 0.6
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 8

        // Link status + HazardBar
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            HazardBar {
                width: 68
                height: 8
                stripeWidth: 5
                stripeGap: 5
                variant: NetworkService.connected ? (NetworkService.state === "limited" ? "warning" : "nominal") : "warning"
                intensity: NetworkService.connected ? 0.85 : 1.0
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: NetworkService.connected
                    ? ("LINK // " + NetworkService.state.toUpperCase())
                    : "[!] LINK // OFFLINE"
                color: NetworkService.connected
                     ? (NetworkService.state === "limited" ? Theme.warning : Theme.nominal)
                     : Theme.warning
                font.pixelSize: Theme.sizeXs
            }
        }

        // SSID
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Mono { text: "SSID"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Mono {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: NetworkService.ssid || "NO CARRIER"
                color: NetworkService.connected ? Theme.text : Theme.muted
                horizontalAlignment: Text.AlignRight
            }
        }

        // Live TX / RX telemetry boxes
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item {
                Layout.fillWidth: true
                implicitHeight: 40
                Rectangle { anchors.fill: parent; color: Theme.base; border.width: 1; border.color: Theme.hairline }
                CornerBrackets { anchors.fill: parent; bracketSize: 6; strokeWidth: 1; chamfer: 0; color: Theme.hairline }
                Mono { x: 8; y: 6; text: "UP // TX"; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
                Mono { x: 8; y: 19; text: root.fmtRate(NetworkService.txRate); font.pixelSize: Theme.sizeMd - 1 }
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: 40
                Rectangle { anchors.fill: parent; color: Theme.base; border.width: 1; border.color: Theme.hairline }
                CornerBrackets { anchors.fill: parent; bracketSize: 6; strokeWidth: 1; chamfer: 0; color: Theme.hairline }
                Mono { x: 8; y: 6; text: "DOWN // RX"; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
                Mono { x: 8; y: 19; text: root.fmtRate(NetworkService.rxRate); color: Theme.nominal; font.pixelSize: Theme.sizeMd - 1 }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

        // Radios summary
        RowLayout {
            Layout.fillWidth: true
            Mono {
                text: "WIFI // " + (NetworkService.wifiOn ? "ON" : "OFF")
                color: NetworkService.wifiOn ? Theme.textSecondary : Theme.muted
                font.pixelSize: Theme.sizeXs
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: "BT // " + (NetworkService.btOn ? (NetworkService.btConnected ? "LINKED" : "POWERED") : "OFF")
                color: NetworkService.btConnected ? Theme.nominal : (NetworkService.btOn ? Theme.textSecondary : Theme.muted)
                font.pixelSize: Theme.sizeXs
            }
        }
    }
}
