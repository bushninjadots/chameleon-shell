pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components
import "BentoLogic.js" as BentoLogic

// BentoHome — the panel's home face: media, VOL / LUM, NET · BT · DND · GLASS tiles, telemetry, one fault line.
// Holds SystemStats / Brightness / Mpris demand while it exists (the panel is open). `changed` fires on any
// tile toggle so the panel can glint once.
ColumnLayout {
    id: home
    required property var panel
    signal changed()
    readonly property alias mediaRow: mediaRow
    readonly property alias lumRow: lumRow
    readonly property alias glassTile: glassTile
    readonly property string barId: home.panel.bar.barId

    readonly property var batt: UPower.displayDevice
    readonly property real battPct: home.batt && home.batt.isPresent ? (home.batt.percentage > 1 ? home.batt.percentage / 100 : home.batt.percentage) : -1
    readonly property bool charging: !!home.batt && home.batt.state === UPowerDeviceState.Charging
    readonly property string faultText: BentoLogic.faultLine({ connected: NetworkService.connected, lastError: NetworkService.lastError,
                                                               cpuTemp: SystemStats.cpuTemp, battPct: home.battPct, charging: home.charging })
    readonly property bool glassOn: ShellState.barValue(home.barId, "prismRim") === true

    // writes prismRim where SYS.CFG's "Prism glass" writes it: the bar's own value if it has one, else global
    function setGlass(on) {
        const scope = ShellState.sourceOf(home.barId, "", "prismRim") === "bar" ? "bars." + home.barId : "global"
        ShellState.set("geometry", scope + ".prismRim", on)
    }
    function pct(v) { return Math.round(Math.max(0, Math.min(1, v)) * 100) + "%" }

    spacing: 6
    Component.onCompleted: { SystemStats.users++; BrightnessService.users++; MprisService.users++; NetworkService.refreshStatus() }
    Component.onDestruction: {
        SystemStats.users = Math.max(0, SystemStats.users - 1)
        BrightnessService.users = Math.max(0, BrightnessService.users - 1)
        MprisService.users = Math.max(0, MprisService.users - 1)
    }

    // ── media ──
    RowLayout {
        id: mediaRow
        Layout.fillWidth: true
        visible: MprisService.hasPlayer
        spacing: 8
        Image {
            visible: String(MprisService.artUrl).length > 0
            source: MprisService.artUrl
            sourceSize: Qt.size(28, 28)
            Layout.preferredWidth: 28; Layout.preferredHeight: 28
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            BentoLabel { Layout.fillWidth: true; text: MprisService.title.toUpperCase() }
            BentoLabel { Layout.fillWidth: true; text: MprisService.artist; color: Theme.textSecondary; font.weight: Font.Medium }
        }
        Repeater {
            model: [ { t: "⏮", a: "previous", n: qsTr("Previous") }, { t: "⏯", a: "togglePlay", n: qsTr("Play or pause") }, { t: "⏭", a: "next", n: qsTr("Next") } ]
            BentoLabel {
                id: tb
                required property var modelData
                text: tb.modelData.t
                font.pixelSize: Theme.sizeMd
                color: tbHit.containsMouse ? Theme.text : Theme.textSecondary
                PanelAction { id: tbHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; label: tb.modelData.n
                              onActivated: MprisService[tb.modelData.a]() }
            }
        }
    }

    // ── VOL / LUM ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        ParametricSlider {
            Layout.fillWidth: true
            settingsRow: true
            label: "VOL"
            striped: home.panel.cockpit
            value: AudioService.volume; to: 1
            onMoved: v => AudioService.setVolume(v)
        }
        BentoLabel {
            text: "APPS ›"
            font.pixelSize: Theme.sizeXs
            color: appsHit.containsMouse ? Theme.text : Theme.textSecondary
            PanelAction { id: appsHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; label: qsTr("Per-app audio")
                          onActivated: home.panel.bar.openBento("audio") }
        }
    }
    ParametricSlider {
        id: lumRow
        Layout.fillWidth: true
        settingsRow: true
        visible: BrightnessService.available
        label: "LUM"
        striped: home.panel.cockpit
        value: BrightnessService.brightness; from: 0.01; to: 1
        onMoved: v => BrightnessService.set(v)
    }

    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }

    // ── tiles ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        BentoTile {
            Layout.fillWidth: true
            label: "NET"; drill: true
            on: NetworkService.wifiOn
            sub: NetworkService.connected ? (NetworkService.ssid || "WIRED") : "OFFLINE"
            onToggled: { NetworkService.setWifi(!NetworkService.wifiOn); home.changed() }
            onDrilled: home.panel.bar.openBento("wifi")
        }
        BentoTile {
            Layout.fillWidth: true
            label: "BT"; drill: true
            on: NetworkService.btOn
            sub: NetworkService.btOn ? (NetworkService.btDevices.filter(d => d.connected).length + " CONNECTED") : "OFF"
            onToggled: { NetworkService.setBt(!NetworkService.btOn); home.changed() }
            onDrilled: home.panel.bar.openBento("bt")
        }
        BentoTile {
            Layout.fillWidth: true
            label: "DND"
            on: NotificationService.dnd
            sub: NotificationService.dnd ? "ON" : "OFF"
            onToggled: { NotificationService.setDnd(!NotificationService.dnd); home.changed() }
        }
        BentoTile {
            id: glassTile
            Layout.fillWidth: true
            label: "GLASS"
            on: home.glassOn
            sub: home.glassOn ? "ON" : "OFF"
            onToggled: { home.setGlass(!home.glassOn); home.changed() }
        }
    }

    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }

    // ── telemetry ──
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        BentoLabel { text: "CPU " + home.pct(SystemStats.cpu); font.weight: Font.Medium }
        BentoLabel { text: "MEM " + home.pct(SystemStats.mem); font.weight: Font.Medium }
        BentoLabel {
            text: "TEMP " + (SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "—")
            font.weight: Font.Medium
        }
        BentoLabel {
            Layout.fillWidth: true
            text: "BAT " + (home.battPct >= 0 ? Math.round(home.battPct * 100) + "% " + (home.charging ? "CHG" : home.batt.state === UPowerDeviceState.FullyCharged ? "FULL" : "DIS") : "AC")
            font.weight: Font.Medium
        }
    }
    RowLayout {
        Layout.fillWidth: true
        visible: home.faultText.length > 0
        spacing: 6
        HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
        BentoLabel { Layout.fillWidth: true; text: home.faultText; color: Theme.warning }
    }
}
