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
// Shape inherits the bar's geometry, so it is rounded in minimal mode and chamfered in cockpit mode.
// Closes on outside click (HyprlandFocusGrab) or a second click on the clock.
PopupWindow {
    id: pop
    required property var bar                                  // the DynamicBar window
    readonly property real gap: 12
    implicitWidth: 580
    implicitHeight: box.height + gap
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: (bar.width - implicitWidth) / 2
    anchor.rect.y: bar.implicitHeight - 4

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible
        onCleared: pop.bar.drawerOpen = false
    }

    Component.onCompleted: { SystemStats.users++; AudioService.spectrumWanted = true }
    Component.onDestruction: { SystemStats.users--; AudioService.spectrumWanted = false }

    // ── data ──
    readonly property var player: {
        const ps = Mpris.players.values
        return ps.find(p => p.isPlaying) || ps[0] || null
    }
    readonly property var batt: UPower.displayDevice
    readonly property real battPct: batt && batt.isPresent ? (batt.percentage > 1 ? batt.percentage / 100 : batt.percentage) : -1
    readonly property bool charging: batt && batt.state === UPowerDeviceState.Charging
    readonly property bool cockpit: (ShellState.bar(bar.barId).shape || "") === "notch"
    readonly property string fault: {
        if (!NetworkService.connected) return "[!] NET // OFFLINE — no connection"
        if (SystemStats.cpuTemp > 85) return "[!] THERMAL // " + Math.round(SystemStats.cpuTemp) + "°C — throttling likely"
        if (battPct >= 0 && battPct < 0.15 && !charging) return "[!] BAT // " + Math.round(battPct * 100) + "% — plug in"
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
        Layout.fillWidth: true; implicitHeight: 42
        Rectangle { anchors.fill: parent; color: Theme.base; border.width: 1; border.color: Theme.hairline }
        CornerBrackets { anchors.fill: parent; bracketSize: 6; strokeWidth: 1; chamfer: 0 }
        Label { x: 10; y: 7; text: cell.title; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        Label { x: 10; y: 20; text: cell.value; color: cell.valueColor; font.pixelSize: Theme.sizeMd }
    }

    // 2px vermilion connector from the clock notch to the island
    Rectangle { x: pop.width / 2 - 1; y: 0; width: 2; height: pop.gap; color: Theme.signal }

    AdaptiveContainer {
        id: box
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: col.implicitHeight + 36
        chamfer: pop.cockpit ? 14 : 0
        borderMode: pop.cockpit ? "double-bevel" : "hairline"

        ColumnLayout {
            id: col
            x: 18; y: 18; width: parent.width - 36
            spacing: 14

            // header
            RowLayout {
                Layout.fillWidth: true
                Label { text: pop.cockpit ? "TACTICAL ISLAND // TELEMETRY & MEDIA DECK" : "MEDIA / TELEMETRY"; font.pixelSize: pop.cockpit ? Theme.sizeSm : Theme.sizeMd }
                Item { Layout.fillWidth: true }
                Label { text: pop.player ? "MPRIS // LIVE" : "MPRIS // IDLE"; color: pop.player ? Theme.nominal : Theme.muted; font.pixelSize: Theme.sizeXs }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // media row: spectrum + track + transport
            Item {
                Layout.fillWidth: true; implicitHeight: 64
                CornerBrackets { anchors.fill: parent; anchors.margins: -6; bracketSize: 8; strokeWidth: 1; chamfer: 0; visible: pop.cockpit }
                Row {
                    id: spec
                    width: 160; height: 56; anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Repeater {
                        model: 16
                        Rectangle {
                            required property int index
                            readonly property real v: (AudioService.spectrum && AudioService.spectrum[index]) || 0
                            width: (spec.width - 15 * spec.spacing) / 16
                            height: Math.max(2, v * spec.height)
                            anchors.bottom: parent.bottom
                            color: v > 0.7 ? Theme.signal : (v > 0.05 ? Theme.nominal : Theme.elevated)
                            Behavior on height { NumberAnimation { duration: 60 } }
                        }
                    }
                }
                Column {
                    x: 184; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 184 - 110; spacing: 4
                    Label { text: "NOW PLAYING // " + (pop.player ? (pop.player.identity || "PLAYER").toUpperCase() : "—"); color: Theme.signal; font.pixelSize: Theme.sizeXs }
                    Label { width: parent.width; elide: Text.ElideRight; text: pop.player ? (pop.player.trackTitle || "Unknown track").toUpperCase() : "NOTHING PLAYING"; font.pixelSize: Theme.sizeMd }
                    Label { width: parent.width; elide: Text.ElideRight; color: Theme.muted; font.weight: Font.Medium
                            text: pop.player ? (pop.player.trackArtist || "") + "   " + pop.mmss(pop.player.position) + " / " + pop.mmss(pop.player.length) : "" }
                }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: [ { t: "|<", a: "previous" }, { t: pop.player && pop.player.isPlaying ? "||" : ">", a: "togglePlaying" }, { t: ">|", a: "next" } ]
                        Rectangle {
                            id: btn
                            required property var modelData
                            required property int index
                            width: 28; height: 22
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
                spacing: 18
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    ParametricSlider {
                        Layout.fillWidth: true
                        label: "VOL // MASTER"; striped: pop.cockpit
                        value: AudioService.volume; to: 1
                        onMoved: v => AudioService.setVolume(v)
                    }
                    ParametricSlider {
                        Layout.fillWidth: true
                        label: "LUM // DISPLAY"; striped: pop.cockpit
                        visible: BrightnessService.available
                        value: BrightnessService.brightness; from: 0.01; to: 1
                        onMoved: v => BrightnessService.set(v)
                    }
                }
                GridLayout {
                    columns: 2; rowSpacing: 8; columnSpacing: 8
                    TacticalToggle { label: "NET"; checked: NetworkService.connected; onToggled: on => NetworkService.setWifi(on) }
                    TacticalToggle { label: "BT"; checked: NetworkService.btOn; onToggled: on => NetworkService.setBt(on) }
                    TacticalToggle { label: "DND"; checked: ShellState.layout.dnd === true; onToggled: on => ShellState.set("layout", "dnd", on) }
                    TacticalToggle { label: "CKP"; checked: pop.cockpit; onToggled: on => ShellState.applyPreset(on ? "cyber-cockpit" : "minimal-islands") }
                }
            }

            // telemetry
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Cell { title: "UP // TX"; value: pop.mbs(NetworkService.txRate) }
                Cell { title: "DOWN // RX"; value: pop.mbs(NetworkService.rxRate); valueColor: Theme.nominal }
                Cell { title: "CPU TEMP"; value: SystemStats.cpuTemp > 0 ? SystemStats.cpuTemp.toFixed(1) + " °C" : "—"
                       valueColor: SystemStats.cpuTemp > 85 ? Theme.warning : Theme.text }
                Cell { title: "BAT // " + (pop.charging ? "CHG" : "DIS"); value: pop.battPct >= 0 ? Math.round(pop.battPct * 100) + "%" + (pop.charging ? " [AC]" : "") : "AC"
                       valueColor: pop.battPct >= 0 && pop.battPct < 0.15 ? Theme.warning : Theme.nominal }
            }

            // status line: amber warning (stripes + [!]) only for a real fault, else a quiet lime nominal line
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 28
                color: "transparent"
                border.width: 1; border.color: pop.fault ? Theme.warning : Theme.hairline
                HazardBar { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 72; height: 10; variant: pop.fault ? "warning" : "nominal"; intensity: pop.fault ? 1 : 0.6 }
                Label {
                    x: 92; anchors.verticalCenter: parent.verticalCenter
                    text: pop.fault || "SYS // NOMINAL — ALL LINKS GREEN"
                    color: pop.fault ? Theme.warning : Theme.nominal
                    font.pixelSize: Theme.sizeXs
                }
            }
        }
    }
}
