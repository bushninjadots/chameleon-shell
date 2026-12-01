pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components
import qs.modules.bento
import "../ControlCenterLayout.js" as LayoutMath

// ControlsCard — VOL / LUM segmented sliders + 2×2 NET / BT / DND / GLASS tiles.
ColumnLayout {
    id: root
    required property var panel
    readonly property alias lumRow: lumRow
    readonly property var glassTile: quickTiles.count ? quickTiles.itemAt(ControlCenterService.quickControls.indexOf("glass")) : null
    readonly property alias quickControlCard: root
    readonly property var labels: ({
        wifi: qsTr("WI-FI"), bt: qsTr("BT"), dnd: qsTr("DND"), glass: qsTr("GLASS"),
        mic: qsTr("MIC MUTE"), power: qsTr("POWER"), vpn: qsTr("VPN")
    })
    readonly property string barId: root.panel.bar.barId
    readonly property bool glassOn: ShellState.barValue(root.barId, "prismRim") === true

    spacing: 6

    function setGlass(on) {
        const scope = ShellState.sourceOf(root.barId, "", "prismRim") === "bar" ? "bars." + root.barId : "global"
        ShellState.set("geometry", scope + ".prismRim", on)
    }

    function state(key) {
        switch (key) {
        case "wifi": return NetworkService.wifiOn
        case "bt": return NetworkService.btOn
        case "dnd": return NotificationService.dnd
        case "glass": return glassOn
        case "mic": return AudioService.micMuted
        case "vpn": return NetworkService.vpns.some(profile => profile.active)
        default: return false
        }
    }

    function detail(key) {
        if (key === "mic") return "audio"
        if (key === "vpn") return "wifi"
        return ["wifi", "bt", "power"].includes(key) ? key : ""
    }

    function available(key) {
        if (key === "bt") return NetworkService.btAvailable
        if (key === "mic") return !!AudioService.source?.audio
        return true
    }

    function busy(key) {
        if (key === "wifi") return NetworkService.wifiRadioBusy
        if (key === "bt") return NetworkService.btRadioBusy
        return false
    }

    function subtitle(key) {
        if (!available(key)) return qsTr("UNAVAILABLE")
        if (key === "power") return BentoPowerService.label(BentoPowerService.current)
        if (key === "vpn" && NetworkService.vpns.length === 0) return qsTr("NO PROFILES")
        if (key === "wifi" && NetworkService.wifiOn && NetworkService.ssid) return qsTr("LINKED")
        if (key === "bt" && NetworkService.btOn) return qsTr("%1 CONN").arg(NetworkService.btDevices.filter(device => device.connected).length)
        return state(key) ? qsTr("ON") : qsTr("OFF")
    }

    function activateSlot(index) {
        const tile = quickTiles.itemAt(index)
        if (tile) activate(tile.modelData, tile.bodyAction)
    }

    function activate(key, opener) {
        if (!available(key) || busy(key)) return
        switch (key) {
        case "wifi": NetworkService.setWifi(!NetworkService.wifiOn); break
        case "bt": NetworkService.setBt(!NetworkService.btOn); break
        case "dnd": NotificationService.setDnd(!NotificationService.dnd); break
        case "glass": setGlass(!glassOn); break
        case "mic": AudioService.toggleMicMute(); break
        default: panel.openSubView(detail(key), opener); return
        }
        panel.changed()
    }

    function refreshPower() {
        if (visible && ControlCenterService.quickControls.includes("power")) BentoPowerService.refresh()
    }
    Component.onCompleted: refreshPower()
    Connections {
        target: ControlCenterService
        function onQuickControlsChanged() { root.refreshPower() }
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
            font.pixelSize: Theme.sizeMd
            color: appsHit.containsMouse ? Theme.text : Theme.textSecondary
            PanelAction {
                id: appsHit
                anchors.fill: parent; anchors.margins: -4
                hoverEnabled: true
                label: qsTr("Per-app audio")
                cursorShape: Qt.PointingHandCursor
                onActivated: root.panel.openSubView("audio", appsHit)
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

        Repeater {
            id: quickTiles
            model: ControlCenterService.quickControls
            BentoTile {
                id: tile
                required property string modelData
                readonly property string destination: root.detail(modelData)
                label: root.labels[modelData]
                drill: destination !== "" && checkable
                checkable: modelData !== "power" && modelData !== "vpn"
                on: root.state(modelData)
                busy: root.busy(modelData)
                canToggle: root.available(modelData)
                sub: root.subtitle(modelData)
                Layout.fillWidth: true
                onToggled: root.activate(modelData, bodyAction)
                onDrilled: root.panel.openSubView(destination, detailsAction)
            }
        }
    }

    GridLayout {
        visible: root.panel.editLayout
        columns: 2
        columnSpacing: 4
        rowSpacing: 4
        Layout.fillWidth: true

        BentoLabel {
            text: qsTr("PINNED CONTROLS")
            Layout.columnSpan: 2
            font.pixelSize: Theme.sizeMd
        }

        Repeater {
            model: 4
            Controls.ComboBox {
                id: picker
                required property int index
                Layout.fillWidth: true
                model: LayoutMath.QUICK_CONTROLS.map(key => root.labels[key])
                currentIndex: LayoutMath.QUICK_CONTROLS.indexOf(ControlCenterService.quickControls[index])
                displayText: (index + 1) + " · " + currentText
                Accessible.name: qsTr("Pinned control %1").arg(index + 1)
                font.family: Theme.font
                font.pixelSize: Theme.sizeMd
                palette.base: Theme.surface
                palette.button: Theme.surface
                palette.buttonText: Theme.text
                palette.text: Theme.text
                palette.highlight: Theme.elevated
                palette.highlightedText: Theme.text
                onActivated: choice => ControlCenterService.setQuickControl(picker.index, LayoutMath.QUICK_CONTROLS[choice])
            }
        }
    }

    BentoFault { message: NetworkService.wifiRadioError }
    BentoFault { message: NetworkService.btRadioError }
}
