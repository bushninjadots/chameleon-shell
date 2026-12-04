pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components

// RelayDeskContent — the Overcast Relay spec-sheet widget (pen.dev sandbox hudwidgets.js) with real data: a
// dot-matrix clock and seconds, a 14-segment seconds bar, the CPU dial, signal and battery rings, and a readout table
// (workspace, windows, memory, temperature, audio, track, power). Services are held only while it is shown.
Item {
    id: root
    property var screen: null
    readonly property bool live: root.visible
    readonly property bool motion: root.live && !Theme.reducedMotion
    property date now: new Date()

    implicitWidth: 360
    implicitHeight: col.implicitHeight + 28

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Relay desk: local time and system readouts")

    Timer {
        interval: 1000; repeat: true; running: root.live; triggeredOnStart: true
        onTriggered: root.now = new Date()
    }
    RelayHold { target: SystemStats; when: root.live }
    RelayHold { target: Hypr; key: "windowUsers"; when: root.live }
    RelayHold { target: MprisService; when: root.live }

    function pad2(n) { return String(n).padStart(2, "0") }
    readonly property int signalPct: Math.round(((NetworkService.networks || []).find(n => n.active) || {}).signal || 0)
    readonly property int sec: root.now.getSeconds()
    readonly property int wsId: Hyprland.monitorFor(root.screen)?.activeWorkspace?.id ?? 1
    readonly property var readouts: [
        { k: "NODE", v: root.pad2(root.wsId), acc: true },
        { k: "PROC", v: root.pad2((Hypr.clients || []).length), acc: false },
        { k: "MEM", v: Math.round(SystemStats.mem * 100) + "%", acc: false },
        { k: "TEMP", v: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "--", acc: true },
        { k: "VOL", v: AudioService.muted ? "MUTE" : Math.round(AudioService.volume * 100) + "%", acc: false },
        { k: "AUDIO", v: MprisService.playing ? "LIVE" : "IDLE", acc: false },
        { k: "TRACK", v: MprisService.hasPlayer ? String(MprisService.title).split(" ")[0].toUpperCase() : "--", acc: true },
        { k: "NET", v: NetworkService.ssid ? "LINK" : "OFF", acc: false },
        { k: "CPU", v: SystemStats.cpuMhz > 0 ? (SystemStats.cpuMhz / 1000).toFixed(1) + "G" : "--", acc: false }
    ]

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35)
        border.width: 1
        border.color: Theme.hairline
    }

    ColumnLayout {
        id: col
        x: 14; y: 14
        width: root.width - 28
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { text: "+"; color: Theme.nominal; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text { text: "LOCAL_TIME"; color: Theme.text; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 1.4 }
                RelayMicro { text: "sector clock · " + (Hyprland.monitorFor(root.screen)?.name ?? "local"); Layout.fillWidth: true; elide: Text.ElideRight }
            }
            RelayMicro { text: "T.M " + root.pad2(root.wsId) }
        }

        RowLayout {
            spacing: 12
            DotMatrixText {
                text: root.pad2(root.now.getHours()) + ":" + root.pad2(root.now.getMinutes())
                dot: 6; gap: 2.6
                onColor: Theme.text
            }
            ColumnLayout {
                spacing: 2
                Layout.alignment: Qt.AlignBottom
                DotMatrixText { text: root.pad2(root.sec); dot: 3.2; gap: 1.4; onColor: Theme.nominal }
                RelayMicro { text: "SEC" }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: root.now.toLocaleDateString(Qt.locale(), "dddd dd MMM yyyy").toUpperCase()
                color: Theme.text
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.sizeSm
                font.letterSpacing: 1
            }
            Row {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: 14
                    Rectangle {
                        required property int index
                        width: 5; height: 8
                        color: index < Math.round(root.sec / 59 * 14) ? Theme.nominal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
                    }
                }
            }
        }

        RowLayout {
            spacing: 10
            RelayDial {
                value: SystemStats.cpu
                orbit: root.sec * 6
                animate: root.motion
            }
            ColumnLayout {
                spacing: 8
                RelayRing {
                    RelayMicro { text: "SIGNAL"; anchors.horizontalCenter: parent.horizontalCenter }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.signalPct > 0 ? String(root.signalPct) : "--"
                        color: Theme.text; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeLg
                    }
                    RelayMicro { text: NetworkService.ssid ? "STABLE" : "NO LINK"; anchors.horizontalCenter: parent.horizontalCenter }
                }
                RelayRing {
                    RelayMicro { text: "POWER"; anchors.horizontalCenter: parent.horizontalCenter }
                    DotMatrixText { text: BatteryWatch.present ? String(Math.round(BatteryWatch.pct * 100)) : "AC"; dot: 2.6; gap: 1.2; anchors.horizontalCenter: parent.horizontalCenter }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 4
            columnSpacing: 4
            Repeater {
                model: root.readouts
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 34
                    color: modelData.acc ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.12) : "transparent"
                    border.width: 1
                    border.color: Theme.hairline
                    Column {
                        x: 6; anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        RelayMicro { text: modelData.k }
                        Text {
                            text: modelData.v
                            color: modelData.acc ? Theme.nominal : Theme.text
                            font.family: Theme.fontDisplay
                            font.pixelSize: Theme.sizeSm
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }
}
