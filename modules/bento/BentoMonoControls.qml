pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components
import qs.modules.bento
import "ControlCenterLayout.js" as LayoutMath

// BentoMonoControls — default frameless right-field lens (CONTROL) in BentoMonolith.
// Uses fading hairlines, VOL/LUM sliders, 2x3 frameless Ink Switches, and a bottom vitals ribbon.
ColumnLayout {
    id: root
    required property var slab
    required property var panel
    signal openVitals()

    readonly property alias lumRow: lumRow
    readonly property var glassTile: {
        const idx = controlKeys.indexOf("glass")
        return idx >= 0 && swRep.count > idx ? swRep.itemAt(idx) : null
    }
    readonly property string barId: root.panel.bar.barId
    readonly property bool glassOn: ShellState.barValue(root.barId, "prismRim") === true
    readonly property var controlKeys: LayoutMath.normalizeQuickControls(ControlCenterService.quickControls)
    readonly property var batt: UPower.displayDevice
    readonly property real battPct: root.batt && root.batt.isPresent
        ? (root.batt.percentage > 1 ? root.batt.percentage / 100 : root.batt.percentage) : -1
    readonly property var labels: ({
        wifi: qsTr("Wi-Fi"), bt: qsTr("Bluetooth"), dnd: qsTr("Do not disturb"), glass: qsTr("Glass"),
        mic: qsTr("Mute microphone"), power: qsTr("Power"), vpn: qsTr("VPN"), night: qsTr("Night light"),
        caffeine: qsTr("Keep awake"), privacy: qsTr("Privacy"), air: qsTr("Airplane mode"), ink: qsTr("Ink flow")
    })
    readonly property var icons: ({
        wifi: "wifi", bt: "bt", dnd: "bell", glass: "panels", mic: "volMute",
        power: "power", vpn: "shield", night: "moon", caffeine: "coffee", privacy: "region", air: "plane", ink: "panels"
    })
    readonly property var flowModes: ([
        { v: "ribbons", t: qsTr("Ribbons") }, { v: "sea", t: qsTr("Sea") }, { v: "threads", t: qsTr("Threads") },
        { v: "aurora", t: qsTr("Aurora") }, { v: "contours", t: qsTr("Contours") }, { v: "vortex", t: qsTr("Currents") },
        { v: "off", t: qsTr("Off") }
    ])
    readonly property string inkLook: (ShellState.layout || {}).inkBackdrop || "ribbons"
    readonly property string wakeMode: (ShellState.layout || {}).pointerInk || "subtle"
    readonly property var wakeModes: (["off", "subtle", "lively"])
    function cycleWake() { ShellState.set("layout", "pointerInk", wakeModes[(wakeModes.indexOf(wakeMode) + 1) % wakeModes.length]) }
    readonly property var glyphModes: ContextProfile.inkGlyphs
    readonly property string glyphMode: (ShellState.layout || {}).inkGlyph || "morph"
    function cycleGlyph() {
        const i = glyphModes.indexOf(glyphMode)
        ShellState.set("layout", "inkGlyph", glyphModes[(i + 1) % glyphModes.length])
    }

    spacing: 12

    function setGlass(on) {
        const scope = ShellState.sourceOf(root.barId, "", "prismRim") === "bar" ? "bars." + root.barId : "global"
        ShellState.set("geometry", scope + ".prismRim", on)
    }

    function cycleInk() {
        const i = flowModes.findIndex(m => m.v === inkLook)
        const next = flowModes[(i + 1) % flowModes.length].v
        ShellState.set("layout", "inkBackdrop", next)
    }

    function state(key) {
        switch (key) {
        case "wifi": return NetworkService.wifiOn
        case "bt": return NetworkService.btOn
        case "dnd": return NotificationService.dnd
        case "glass": return glassOn
        case "mic": return AudioService.micMuted
        case "vpn": return NetworkService.vpns.some(p => p.active)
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
        if (!available(key)) return qsTr("Unavailable")
        if (key === "power") return BentoPowerService.label(BentoPowerService.current)
        if (key === "vpn" && NetworkService.vpns.length === 0) return qsTr("Nothing set up")
        if (key === "night" && NightLightService.error) return "[!] " + qsTr("hyprsunset is missing")
        if (key === "night" && NightLightService.enabled) return NightLightService.temperature + "K"
        if (key === "caffeine" && CaffeineService.enabled) return qsTr("Awake")
        if (key === "air" && NetworkService.airplaneError) return NetworkService.airplaneError
        if (key === "air" && NetworkService.airplaneHard) return "[!] " + qsTr("Off by a switch")
        if (key === "privacy") return PrivacyWatch.active ? PrivacyWatch.tags.join(" ") + " " + qsTr("in use") : qsTr("Clear")
        if (key === "wifi" && NetworkService.wifiOn && NetworkService.ssid) return NetworkService.ssid
        if (key === "bt" && NetworkService.btOn) {
            const n = NetworkService.btDevices.filter(d => d.connected).length
            return n > 0 ? qsTr("%1 connected").arg(n) : qsTr("Ready")
        }
        if (key === "glass") return glassOn ? qsTr("Prism") : qsTr("Flat")
        if (key === "ink") { const m = flowModes.find(x => x.v === inkLook); return m ? m.t : inkLook }
        if (key === "dnd") return NotificationService.dnd ? qsTr("Silent") : qsTr("Off")
        return state(key) ? qsTr("On") : qsTr("Off")
    }

    function activateSlot(index) {
        const sw = swRep.itemAt(index)
        if (sw) activate(sw.modelData, sw.bodyAction)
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
        case "privacy": Ui.privacyOpen = true; return
        default: panel.openSubView(detail(key), opener); return
        }
        panel.changed()
    }

    Component.onCompleted: if (visible && controlKeys.includes("power")) BentoPowerService.refresh()
    onVisibleChanged: if (visible && controlKeys.includes("power")) BentoPowerService.refresh()

    // VOL + LUM hairline sliders
    ParametricSlider {
        id: volRow
        settingsRow: true; label: "Volume"; striped: root.panel.cockpit
        value: AudioService.volume; to: 1; Layout.fillWidth: true
        onMoved: v => AudioService.setVolume(v)
        TextMetrics { id: volMetrics; font.family: Theme.font; font.pixelSize: volRow.textSize; font.weight: Font.Bold; text: volRow.label }
        BentoLabel {
            x: Math.ceil(volMetrics.advanceWidth + volRow.label.length * 0.8) + 10
            y: volRow.inlineHeader ? Math.round((volRow.height - height) / 2) : Math.round((13 - height) / 2)
            text: qsTr("Audio ›"); font.pixelSize: Theme.sizeRead
            color: appsHit.containsMouse || appsHit.activeFocus ? Theme.signal : Theme.textSecondary
            PanelAction {
                id: appsHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true
                label: qsTr("Audio devices and app volume"); cursorShape: Qt.PointingHandCursor
                onActivated: root.panel.openSubView("audio", appsHit)
            }
        }
    }

    ParametricSlider {
        id: lumRow
        settingsRow: true; visible: BrightnessService.available
        label: "Brightness"; striped: root.panel.cockpit
        value: BrightnessService.brightness; from: 0.01; to: 1; Layout.fillWidth: true
        onMoved: v => BrightnessService.set(v)
    }

    // Fading hairline divider
    Rectangle {
        implicitHeight: 1; Layout.fillWidth: true; opacity: 0.65
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.15; color: Theme.hairline }
            GradientStop { position: 0.85; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // 2x3 Frameless Ink Switches
    GridLayout {
        columns: 2; columnSpacing: 12; rowSpacing: 10
        Layout.fillWidth: true
        Repeater {
            id: swRep
            model: root.controlKeys
            BentoMonoSwitch {
                id: sw
                required property string modelData
                readonly property string destination: root.detail(modelData)
                label: root.labels[modelData] || modelData
                iconName: root.icons[modelData] || "dots"
                checkable: modelData !== "power" && modelData !== "vpn"
                drill: destination !== "" && checkable
                navOnly: destination !== "" && !checkable
                on: root.state(modelData)
                busy: root.busy(modelData)
                canToggle: root.available(modelData)
                sub: root.subtitle(modelData)
                Layout.fillWidth: true
                onToggled: { root.slab.burstAt(sw, 28); root.activate(modelData, sw.bodyAction) }
                onDrilled: root.panel.openSubView(destination, sw.detailsAction)
            }
        }
    }

    BentoFault { message: NetworkService.wifiRadioError }

    Item { Layout.fillHeight: true }

    // Flowy GPU backdrop live switcher (applies across Control Center, Notes, Search & Overview)
    RowLayout {
        Layout.fillWidth: true
        id: inkRow
        spacing: 6
        readonly property bool compact: width < flowOptions.implicitWidth + wakeChip.implicitWidth + glyphChip.implicitWidth + 40 + backdropMetrics.advanceWidth
        TextMetrics { id: backdropMetrics; font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 0.5; text: qsTr("Backdrop") }
        BentoLabel {
            Layout.fillWidth: inkRow.compact
            Layout.preferredWidth: inkRow.compact ? implicitWidth : backdropMetrics.advanceWidth
            text: inkRow.compact ? qsTr("Backdrop: %1").arg(root.flowModes.find(m => m.v === root.inkLook)?.t ?? "") : qsTr("Backdrop")
            font.pixelSize: Theme.sizeRead
            font.weight: Font.Bold
            color: flowCycle.activeFocus ? Theme.signal : inkRow.compact ? Theme.text : Theme.muted
            PanelAction {
                id: flowCycle; anchors.fill: parent; visible: inkRow.compact; cursorShape: Qt.PointingHandCursor
                label: qsTr("Ink backdrop: %1 — click to cycle").arg(root.inkLook)
                onActivated: { root.cycleInk(); root.slab.burstAt(flowCycle, 22); root.panel.changed() }
            }
        }
        Row {
            id: flowOptions
            visible: !inkRow.compact
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.flowModes
                Item {
                    id: flowOpt
                    required property var modelData
                    readonly property bool act: root.inkLook === modelData.v
                    implicitWidth: flowLbl.implicitWidth + 4
                    implicitHeight: 18
                    BentoLabel {
                        id: flowLbl
                        anchors.centerIn: parent
                        text: flowOpt.modelData.t
                        font.pixelSize: Theme.sizeRead
                        font.weight: flowOpt.act ? Font.Bold : Font.Medium
                        color: flowOpt.act ? Theme.signal : (flowAct.containsMouse || flowAct.activeFocus ? Theme.text : Theme.textSecondary)
                    }
                    Rectangle {
                        visible: flowOpt.act
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 1.5; radius: 1; color: Theme.signal
                    }
                    PanelAction {
                        id: flowAct
                        anchors.fill: parent; anchors.margins: -3; hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.RadioButton; Accessible.checked: flowOpt.act
                        label: qsTr("Ink backdrop: %1").arg(flowOpt.modelData.t)
                        onActivated: {
                            ShellState.set("layout", "inkBackdrop", flowOpt.modelData.v)
                            root.slab.burstAt(flowOpt, 24)
                            root.panel.changed()
                        }
                    }
                }
            }
        }
        Rectangle {
            id: wakeChip
            readonly property bool on: root.wakeMode !== "off"
            implicitWidth: wakeLbl.implicitWidth + 12; implicitHeight: 22; radius: Theme.corner(4)
            color: on ? Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.16) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65)
            border.width: 1; border.color: wakeAct.activeFocus ? Theme.signal : (on ? Theme.prismPrimary : Theme.outline)
            BentoLabel { id: wakeLbl; anchors.centerIn: parent; text: qsTr("Pointer ink: %1").arg(root.wakeMode); font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; color: wakeChip.on ? Theme.text : Theme.textSecondary }
            PanelAction {
                id: wakeAct; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                label: qsTr("Pointer ink wake: %1 — click to cycle").arg(root.wakeMode)
                onActivated: { root.cycleWake(); root.slab.burstAt(wakeChip, 22); root.panel.changed() }
            }
        }
        Rectangle {
            id: glyphChip
            implicitWidth: glyphLbl.implicitWidth + 12; implicitHeight: 22; radius: Theme.corner(4)
            color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.16)
            border.width: 1; border.color: glyphAct.activeFocus ? Theme.signal : Theme.prismPrimary
            BentoLabel { id: glyphLbl; anchors.centerIn: parent; text: qsTr("Shape: %1").arg(root.glyphMode); font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; color: Theme.text }
            PanelAction {
                id: glyphAct; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                label: qsTr("Arrival glyph shape: %1 — click to cycle").arg(root.glyphMode)
                onActivated: { root.cycleGlyph(); root.slab.burstAt(glyphChip, 22); root.panel.changed() }
            }
        }
    }

    // Fading hairline above telemetry ribbon
    Rectangle {
        implicitHeight: 1; Layout.fillWidth: true; opacity: 0.55
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.15; color: Theme.hairline }
            GradientStop { position: 0.85; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Compact clickable vitals ribbon
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        BentoLabel {
            Layout.fillWidth: true
            text: (SystemStats.cpuAvailable ? "CPU " + Math.round(SystemStats.cpu * 100) + "%" : "CPU —")
                + "  ·  " + (SystemStats.memTotalGiB > 0 ? "Memory " + Math.round(SystemStats.mem * 100) + "%" : "Memory —")
                + (SystemStats.cpuTemp > 0 ? "  ·  " + Math.round(SystemStats.cpuTemp) + "°C" : "")
                + (SystemStats.diskSize > 0 ? "  ·  Disk " + Math.round(SystemStats.diskUsed / SystemStats.diskSize * 100) + "%" : "")
            font.pixelSize: Theme.sizeRead
            color: vitalsHit.containsMouse || vitalsHit.activeFocus ? Theme.text : Theme.textSecondary
            PanelAction {
                id: vitalsHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor; label: qsTr("Open system vitals")
                onActivated: root.openVitals()
            }
        }
        BentoLabel {
            text: (root.battPct < 0 ? "Plugged in" : "Battery " + Math.round(root.battPct * 100) + "%") + " ›"
            font.pixelSize: Theme.sizeRead
            color: batHit.containsMouse || batHit.activeFocus ? Theme.signal : Theme.textSecondary
            PanelAction {
                id: batHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor; label: qsTr("Battery and power profiles")
                onActivated: root.panel.openSubView("power", batHit)
            }
        }
    }
}
