pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// ControlsCard — VOL / LUM segmented sliders + 2×2 NET / BT / DND / GLASS tiles.
ColumnLayout {
    id: root
    required property var panel
    readonly property alias lumRow: lumRow
    readonly property alias glassTile: glassTile
    readonly property string barId: root.panel.bar.barId
    readonly property bool glassOn: ShellState.barValue(root.barId, "prismRim") === true

    spacing: 6

    function setGlass(on) {
        const scope = ShellState.sourceOf(root.barId, "", "prismRim") === "bar" ? "bars." + root.barId : "global"
        ShellState.set("geometry", scope + ".prismRim", on)
    }

    RowLayout {
        spacing: 8
        Layout.fillWidth: true
        ParametricSlider {
            settingsRow: true
            label: "VOL"
            striped: root.panel.cockpit
            value: AudioService.volume; to: 1
            Layout.fillWidth: true
            onMoved: v => AudioService.setVolume(v)
        }
        BentoLabel {
            text: "APPS ›"
            font.pixelSize: Theme.sizeXs
            color: appsHit.containsMouse ? Theme.text : Theme.textSecondary
            PanelAction {
                id: appsHit
                anchors.fill: parent; anchors.margins: -4
                hoverEnabled: true
                label: qsTr("Per-app audio")
                cursorShape: Qt.PointingHandCursor
                onActivated: root.panel.openSubView("audio")
            }
        }
    }

    ParametricSlider {
        id: lumRow
        settingsRow: true
        visible: BrightnessService.available
        label: "LUM"
        striped: root.panel.cockpit
        value: BrightnessService.brightness; from: 0.01; to: 1
        Layout.fillWidth: true
        onMoved: v => BrightnessService.set(v)
    }

    GridLayout {
        columns: 2
        rowSpacing: 4
        columnSpacing: 4
        Layout.fillWidth: true

        BentoTile {
            label: "NET"; drill: true
            on: NetworkService.wifiOn
            sub: NetworkService.connected ? (NetworkService.ssid || "WIRED") : "OFFLINE"
            Layout.fillWidth: true
            onToggled: { NetworkService.setWifi(!NetworkService.wifiOn); root.panel.changed() }
            onDrilled: root.panel.openSubView("wifi")
        }
        BentoTile {
            label: "BT"; drill: true
            on: NetworkService.btOn
            sub: NetworkService.btOn ? (NetworkService.btDevices.filter(d => d.connected).length + " CONN") : "OFF"
            Layout.fillWidth: true
            onToggled: { NetworkService.setBt(!NetworkService.btOn); root.panel.changed() }
            onDrilled: root.panel.openSubView("bt")
        }
        BentoTile {
            label: "DND"
            on: NotificationService.dnd
            sub: NotificationService.dnd ? "ON" : "OFF"
            Layout.fillWidth: true
            onToggled: { NotificationService.setDnd(!NotificationService.dnd); root.panel.changed() }
        }
        BentoTile {
            id: glassTile
            label: "GLASS"
            on: root.glassOn
            sub: root.glassOn ? "ON" : "OFF"
            Layout.fillWidth: true
            onToggled: { root.setGlass(!root.glassOn); root.panel.changed() }
        }
    }
}
