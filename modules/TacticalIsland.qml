pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import qs.services
import qs.components

// TacticalIsland — the media & telemetry drawer that drops from the clock (Figma slice 02 / screen 02).
// The controls use a bounded panel chassis and retain their connector to the bar.
// Closes on outside click (HyprlandFocusGrab) or a second click on the clock.
PopupWindow {
    id: pop
    NetDemand { rates: true }   // loaded only while the drawer is open
    required property var bar                                  // the DynamicBar window
    // island morph: the drawer grows out of the clock's island through a neck (IslandNeck), not a connector line
    readonly property real hostEdge: bar.barH === undefined ? -1
        : Math.max(((bar.isRuler || bar.attach === "flush") ? 0 : bar.inset) + bar.barH, bar.bezelMerged ? ShellState.bezelRimTop : 0)
    readonly property bool morph: hostEdge >= 0 && !bar.isBottom
    readonly property real gap: morph ? 8 : 6
    implicitWidth: 430
    implicitHeight: box.height + gap
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: (bar.width - implicitWidth) / 2
    anchor.rect.y: morph ? hostEdge : bar.implicitHeight - 4

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible
        onCleared: pop.bar.drawerOpen = false
    }

    // cava is held by the SpectrumVis below (spectrumUsers refcount, only while it is visible)
    Component.onCompleted: { SystemStats.users++; BrightnessService.users++; Qt.callLater(reveal.play) }
    Component.onDestruction: { SystemStats.users--; BrightnessService.users = Math.max(0, BrightnessService.users - 1) }

    // ── data ──
    readonly property var player: {
        const ps = Mpris.players.values
        return ps.find(p => p.isPlaying) || ps[0] || null
    }
    readonly property var batt: UPower.displayDevice
    readonly property real battPct: batt && batt.isPresent ? (batt.percentage > 1 ? batt.percentage / 100 : batt.percentage) : -1
    readonly property bool charging: batt && batt.state === UPowerDeviceState.Charging
    readonly property bool fullyCharged: batt && batt.state === UPowerDeviceState.FullyCharged
    readonly property bool limitedLink: NetworkService.state === "limited"
    readonly property bool cockpit: (ShellState.bar(bar.barId).shape || "") === "notch"
    readonly property string fault: {
        if (!NetworkService.connected) return "[!] NET // OFFLINE — no connection"
        if (SystemStats.cpuTemp > 85) return "[!] THERMAL // " + Math.round(SystemStats.cpuTemp) + "°C — throttling likely"
        if (battPct >= 0 && battPct < 0.15 && !charging) return "[!] BAT // " + Math.round(battPct * 100) + "% — plug in"
        if (limitedLink) return "[!] NET // LIMITED — check connection"
        return ""
    }
    Timer { interval: 1000; running: pop.player && pop.player.isPlaying; repeat: true; onTriggered: pop.player.positionChanged() }
    function mmss(s) { s = Math.max(0, Math.floor(s || 0)); return String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0") }
    function mbs(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : (b / 1024).toFixed(0) + " KB/s" }

    component Label: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 0.8
    }
    component Cell: Item {
        id: cell
        property string title: ""
        property string value: ""
        property color valueColor: Theme.text
        Layout.fillWidth: true; implicitHeight: 30
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.hairline }
        Label { x: 6; y: 4; text: cell.title; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        Label { x: 6; y: 14; text: cell.value; color: cell.valueColor; font.pixelSize: Theme.sizeSm }
    }

    IslandNeck {
        visible: pop.morph
        width: pop.width; height: pop.gap
        x1: pop.width / 2 - 48; x2: pop.width / 2 + 48
        fillColor: box.fillColor
        strokeColor: box.lineColor
        strokeWidth: box.lineBorder ? box.borderSize : 0
        z: 1
    }
    Rectangle { visible: !pop.morph; x: pop.width / 2 - 1; y: 0; width: 2; height: pop.gap; color: Theme.decor }

    AdaptiveContainer {
        id: box
        chassisProfile: "panel"
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: col.implicitHeight + 20
        corners: ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } })
        focus: true
        Keys.onEscapePressed: pop.bar.drawerOpen = false

        ColumnLayout {
            id: col
            x: 10; y: 10; width: parent.width - 20
            spacing: 7

            // header
            RowLayout {
                Layout.fillWidth: true
                Label { text: "SYSTEM CONTROLS"; font.pixelSize: Theme.sizeMd }
                Item { Layout.fillWidth: true }
                Label {
                    text: !NetworkService.connected ? "NO ACTIVE LINK"
                          : pop.limitedLink ? "[!] LINK LIMITED" : "LINK CONNECTED"
                    color: !NetworkService.connected ? Theme.textSecondary : pop.limitedLink ? Theme.warning : Theme.nominal
                    font.pixelSize: Theme.sizeXs
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // media row: spectrum + track + transport
            Item {
                Layout.fillWidth: true; implicitHeight: 40
                CornerBrackets { anchors.fill: parent; anchors.margins: -3; bracketSize: 6; strokeWidth: 1; chamfer: 0; visible: pop.cockpit }
                // the shared visualiser in the style chosen in SYS.CFG (components/SpectrumVis)
                SpectrumVis {
                    id: spec
                    width: 112; height: 36; anchors.verticalCenter: parent.verticalCenter
                }
                Column {
                    x: 124; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 124 - 78; spacing: 2
                    Label { text: "NOW PLAYING // " + (pop.player ? (pop.player.identity || "PLAYER").toUpperCase() : "—"); color: Theme.signal; font.pixelSize: Theme.sizeXs }
                    // the title swaps on a shared vertical axis when the track changes (inspiration R7)
                    StatusMorph {
                        width: parent.width; elide: Text.ElideRight; direction: -1
                        text: pop.player ? (pop.player.trackTitle || "Unknown track").toUpperCase() : "NOTHING PLAYING"
                        color: Theme.text
                        font { pixelSize: Theme.sizeSm; weight: Font.Bold; letterSpacing: 0.8 }
                    }
                    Label { width: parent.width; elide: Text.ElideRight; color: Theme.textSecondary; font.weight: Font.Medium
                            text: pop.player ? (pop.player.trackArtist || "") + "   " + pop.mmss(pop.player.position) + " / " + pop.mmss(pop.player.length) : "" }
                }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Repeater {
                        model: [ { t: "|<", a: "previous" }, { t: pop.player && pop.player.isPlaying ? "||" : ">", a: "togglePlaying" }, { t: ">|", a: "next" } ]
                        Rectangle {
                            id: btn
                            required property var modelData
                            required property int index
                            width: 22; height: 16
                            color: index === 1 && pop.player && pop.player.isPlaying ? Theme.signal : (m.containsMouse ? Theme.elevated : "transparent")
                            border.width: 1; border.color: Theme.hairline
                            Label { anchors.centerIn: parent; text: btn.modelData.t; color: btn.index === 1 && pop.player && pop.player.isPlaying ? Theme.base : Theme.text }
                            MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; enabled: !!pop.player; onClicked: pop.player[btn.modelData.a]() }
                        }
                    }
                }
            }

            // sliders + toggles
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label { text: "Sound & display"; color: Theme.textSecondary }
                    ParametricSlider {
                        Layout.fillWidth: true
                        label: "System volume"; striped: pop.cockpit
                        value: AudioService.volume; to: 1
                        onMoved: v => AudioService.setVolume(v)
                    }
                    ParametricSlider {
                        Layout.fillWidth: true
                        label: "Brightness"; striped: pop.cockpit
                        visible: BrightnessService.available
                        value: BrightnessService.brightness; from: 0.01; to: 1
                        onMoved: v => BrightnessService.set(v)
                    }
                }
                GridLayout {
                    columns: 2; rowSpacing: 4; columnSpacing: 4
                    Label { text: "Connections"; color: Theme.textSecondary; Layout.columnSpan: 2 }
                    TacticalToggle { settingsRow: true; label: "Wi-Fi"; checked: NetworkService.wifiOn; onToggled: on => NetworkService.setWifi(on) }
                    TacticalToggle { settingsRow: true; label: "Bluetooth"; checked: NetworkService.btOn; onToggled: on => NetworkService.setBt(on) }
                    TacticalToggle { settingsRow: true; Layout.columnSpan: 2; label: "Do not disturb"; checked: NotificationService.dnd; onToggled: on => NotificationService.setDnd(on) }
                }
            }

            // telemetry
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Cell { title: "UP // TX"; value: pop.mbs(NetworkService.txRate) }
                Cell { title: "DOWN // RX"; value: pop.mbs(NetworkService.rxRate) }
                Cell { title: "CPU TEMP"; value: SystemStats.cpuTemp > 0 ? SystemStats.cpuTemp.toFixed(1) + " °C" : "—"
                       valueColor: SystemStats.cpuTemp > 85 ? Theme.warning : Theme.text }
                Cell { title: pop.battPct < 0 ? "BAT" : "BAT // " + (pop.charging ? "CHG" : pop.fullyCharged ? "FULL" : "DIS")
                       value: pop.battPct >= 0 ? Math.round(pop.battPct * 100) + "%" + (pop.charging ? " [AC]" : "") : "AC"
                       valueColor: pop.battPct >= 0 && pop.battPct < 0.15 ? Theme.warning : Theme.nominal }
            }

            // status line: shown only for a real fault — amber warning with stripes and [!]
            Rectangle {
                visible: pop.fault.length > 0
                Layout.fillWidth: true; implicitHeight: 18
                color: "transparent"
                border.width: 1; border.color: Theme.warning
                HazardBar { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 6; variant: "warning"; intensity: 1 }
                Label {
                    x: 58; anchors.verticalCenter: parent.verticalCenter
                    text: pop.fault
                    color: Theme.warning
                    font.pixelSize: Theme.sizeXs
                }
            }
        }
    }

    // the drawer materialises as a dot-matrix sweep from the bar edge (inspiration R4)
    PixelReveal { id: reveal; x: box.x; y: box.y; width: box.width; height: box.height; z: 10; cut: 8; fromTop: true }
}
