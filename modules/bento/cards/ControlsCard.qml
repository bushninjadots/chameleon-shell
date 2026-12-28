pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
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
        mic: qsTr("MIC MUTE"), power: qsTr("POWER"), vpn: qsTr("VPN"), night: qsTr("NIGHT"), caffeine: qsTr("AWAKE"), privacy: qsTr("PRIVACY"), air: qsTr("AIRPLANE"), ink: qsTr("INK FLOW")
    })
    readonly property var icons: ({
        wifi: "wifi", bt: "bt", dnd: "bell", glass: "panels", mic: "volMute",
        power: "power", vpn: "shield", night: "moon", caffeine: "coffee", privacy: "region", air: "plane", ink: "panels"
    })
    readonly property var flowModes: (["ribbons", "sea", "threads", "aurora", "contours", "vortex", "off"])
    readonly property var flowNames: ({ ribbons: qsTr("RIBBONS"), sea: qsTr("SEA"), threads: qsTr("THREADS"), aurora: qsTr("AURORA"), contours: qsTr("CONTOURS"), vortex: qsTr("CURRENTS"), off: qsTr("OFF") })
    readonly property string inkLook: (ShellState.layout || {}).inkBackdrop || "ribbons"
    readonly property string barId: root.panel.bar.barId
    readonly property bool glassOn: ShellState.barValue(root.barId, "prismRim") === true

    spacing: 6

    function setGlass(on) {
        const scope = ShellState.sourceOf(root.barId, "", "prismRim") === "bar" ? "bars." + root.barId : "global"
        ShellState.set("geometry", scope + ".prismRim", on)
    }

    function cycleInk() {
        const i = flowModes.indexOf(inkLook)
        ShellState.set("layout", "inkBackdrop", flowModes[(i + 1) % flowModes.length])
    }

    function state(key) {
        switch (key) {
        case "wifi": return NetworkService.wifiOn
        case "bt": return NetworkService.btOn
        case "dnd": return NotificationService.dnd
        case "glass": return glassOn
        case "mic": return AudioService.micMuted
        case "vpn": return NetworkService.vpns.some(profile => profile.active)
        case "night": return NightLightService.enabled
        case "caffeine": return CaffeineService.enabled
        case "privacy": return PrivacyWatch.active
        case "air": return NetworkService.airplane
        case "ink": return inkLook !== "off"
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
        if (key === "air") return NetworkService.airplaneBusy
        return false
    }

    function subtitle(key) {
        if (!available(key)) return qsTr("UNAVAILABLE")
        if (key === "power") return BentoPowerService.label(BentoPowerService.current)
        if (key === "vpn" && NetworkService.vpns.length === 0) return qsTr("NO PROFILES")
        if (key === "night" && NightLightService.error) return "[!] " + qsTr("NO HYPRSUNSET")
        if (key === "night" && NightLightService.enabled) return NightLightService.temperature + "K"
        if (key === "caffeine" && CaffeineService.enabled) return qsTr("NO SLEEP")
        if (key === "air" && NetworkService.airplaneError) return NetworkService.airplaneError
        if (key === "air" && NetworkService.airplaneHard) return "[!] " + qsTr("HW SWITCH")
        if (key === "privacy") return PrivacyWatch.active ? PrivacyWatch.tags.join(" ") + " " + qsTr("IN USE") : qsTr("CLEAR")
        if (key === "wifi" && NetworkService.wifiOn && NetworkService.ssid) return qsTr("LINKED")
        if (key === "bt" && NetworkService.btOn) return qsTr("%1 CONN").arg(NetworkService.btDevices.filter(device => device.connected).length)
        if (key === "ink") return flowNames[inkLook] || inkLook.toUpperCase()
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
        case "night": NightLightService.setEnabled(!NightLightService.enabled); break
        case "caffeine": CaffeineService.setEnabled(!CaffeineService.enabled); break
        case "air": NetworkService.setAirplane(!NetworkService.airplane); break
        case "ink": cycleInk(); break
        case "privacy": Ui.privacyOpen = true; return   // the controls live in the Privacy panel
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

    // VOL spans the card like LUM (same header + track geometry); the per-app link rides in its label slot, after
    // the label, instead of squeezing the track from the side
    ParametricSlider {
        id: volRow
        settingsRow: true
        label: "VOL"
        striped: root.panel.cockpit
        value: AudioService.volume; to: 1
        Layout.fillWidth: true
        onMoved: v => AudioService.setVolume(v)
        TextMetrics { id: volLabelMetrics; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; text: volRow.label }
        BentoLabel {
            x: Math.ceil(volLabelMetrics.advanceWidth + volRow.label.length * 0.8) + 10
            y: volRow.inlineHeader ? Math.round((volRow.height - height) / 2) : Math.round((13 - height) / 2)
            text: qsTr("AUDIO ›")
            font.pixelSize: Theme.sizeXs
            color: appsHit.containsMouse || appsHit.activeFocus ? Theme.text : Theme.textSecondary
            PanelAction {
                id: appsHit
                anchors.fill: parent; anchors.margins: -4
                hoverEnabled: true
                label: qsTr("Audio devices and app volume")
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
        rowSpacing: 6
        columnSpacing: 6
        Layout.fillWidth: true

        Repeater {
            id: quickTiles
            model: ControlCenterService.quickControls
            BentoTile {
                id: tile
                required property string modelData
                readonly property string destination: root.detail(modelData)
                label: root.labels[modelData]
                iconName: root.icons[modelData] || "dots"
                drill: destination !== "" && checkable
                checkable: modelData !== "power" && modelData !== "vpn"
                on: root.state(modelData)
                busy: root.busy(modelData)
                canToggle: root.available(modelData)
                sub: root.subtitle(modelData)
                Layout.fillWidth: true
                onToggled: {
                    if (root.panel && root.panel.boxItem && root.panel.boxItem.burstAt) root.panel.boxItem.burstAt(tile, 32)
                    root.activate(modelData, bodyAction)
                }
                onDrilled: root.panel.openSubView(destination, detailsAction)
            }
        }
    }

    Loader {
        active: root.panel.editLayout
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: active && item ? item.implicitHeight : 0
        sourceComponent: GridLayout {
            columns: 2
            columnSpacing: 4
            rowSpacing: 4

            BentoLabel {
                text: qsTr("PINNED CONTROLS")
                Layout.columnSpan: 2
                font.pixelSize: Theme.sizeMd
            }

            // one chip per pinned slot: ‹ › (or arrow keys) step through the controls; a control already pinned swaps places
            Repeater {
                model: LayoutMath.QUICK_SLOTS
                Rectangle {
                    id: picker
                    required property int index
                    readonly property string key: ControlCenterService.quickControls[picker.index] || ""
                    function step(dir) {
                        const all = LayoutMath.QUICK_CONTROLS
                        const i = all.indexOf(picker.key)
                        ControlCenterService.setQuickControl(picker.index, all[(i + (dir < 0 ? all.length - 1 : 1)) % all.length])
                    }
                    Layout.fillWidth: true
                    implicitHeight: 24
                    radius: Theme.corner(3)
                    color: Theme.surface
                    border.width: 1
                    border.color: picker.activeFocus ? Theme.signal : Theme.hairline
                    activeFocusOnTab: true
                    Accessible.role: Accessible.SpinBox
                    Accessible.name: qsTr("Pinned control %1: %2. Left and right arrows change it").arg(picker.index + 1).arg(root.labels[picker.key] || "")
                    Keys.onLeftPressed: picker.step(-1)
                    Keys.onRightPressed: picker.step(1)
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 4; anchors.rightMargin: 4
                        spacing: 2
                        BentoLabel {
                            text: "‹"; font.pixelSize: Theme.sizeLg; color: prevHit.containsMouse ? Theme.text : Theme.textSecondary
                            Layout.preferredWidth: 14; horizontalAlignment: Text.AlignHCenter
                            MouseArea {
                                id: prevHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: picker.step(-1)
                                Accessible.role: Accessible.Button; Accessible.name: qsTr("Previous control"); Accessible.onPressAction: picker.step(-1)
                            }
                        }
                        BentoLabel {
                            text: (picker.index + 1) + " · " + (root.labels[picker.key] || "—")
                            font.pixelSize: Theme.sizeMd
                            horizontalAlignment: Text.AlignHCenter
                            Layout.fillWidth: true
                        }
                        BentoLabel {
                            text: "›"; font.pixelSize: Theme.sizeLg; color: nextHit.containsMouse ? Theme.text : Theme.textSecondary
                            Layout.preferredWidth: 14; horizontalAlignment: Text.AlignHCenter
                            MouseArea {
                                id: nextHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: picker.step(1)
                                Accessible.role: Accessible.Button; Accessible.name: qsTr("Next control"); Accessible.onPressAction: picker.step(1)
                            }
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        BentoLabel { Layout.fillWidth: true; text: qsTr("FLOW BACKDROP"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
        BentoPillChip {
            id: gridFlowChip
            compact: true
            active: root.inkLook !== "off"
            text: root.flowNames[root.inkLook] || root.inkLook.toUpperCase()
            label: qsTr("Cycle flowy ink backdrop design")
            onActivated: {
                if (root.panel && root.panel.boxItem && root.panel.boxItem.burstAt) root.panel.boxItem.burstAt(gridFlowChip, 24)
                root.cycleInk()
                root.panel.changed()
            }
        }
    }

    BentoFault { message: NetworkService.wifiRadioError }
    BentoFault { message: NetworkService.btRadioError }
}
