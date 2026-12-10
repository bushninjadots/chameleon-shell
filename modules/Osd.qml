pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// Osd — volume / brightness popup (replaces halo's osd). Volume shows on any PipeWire change by itself;
// brightness keys call `chameleon osd brightness` (brightnessctl has no change signal) which re-reads and shows.
// Stays quiet about volume while the Volume island popup is open: that popup already shows the level.
// Compact strip at the bottom centre: label · segmented meter · value. Muted = muted colours, never amber.
// Focus (Do Not Disturb, Super+D / the DND tile / the FOCUS tag) shows a text strip instead: "FOCUS ON" / "FOCUS OFF".
PanelWindow {
    id: win
    property string kind: "VOL"
    property real value: 0
    property bool muted: false
    property bool armed: false               // ignore the values PipeWire reports at startup
    property string message: ""              // a text strip (no meter) while non-empty
    property bool messageOn: false
    readonly property bool volumeShown: Ui.islandPopup.indexOf(".volume#") >= 0 || ActivityService.ownsVolume
    visible: hideTimer.running
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors.bottom: true
    margins.bottom: ShellState.bottomBarReservedHeight + 48
    // pill bars (cornerRadius 999) make this a capsule: pad the row past the end caps and size the strip to fit
    readonly property real pad: Math.max(10, Math.min(osdBox.effRadius, implicitHeight / 2))
    implicitWidth: Math.max(236, Math.ceil(osdRow.implicitWidth + pad * 2)); implicitHeight: 30
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    function show(kind, value, muted) { win.message = ""; win.kind = kind; win.value = value; win.muted = !!muted; hideTimer.interval = 1300; hideTimer.restart() }
    function say(kind, on, text) { win.kind = kind; win.messageOn = on; win.message = text; win.muted = false; hideTimer.interval = 2200; hideTimer.restart() }
    Timer { id: hideTimer; interval: 1300 }
    Connections {
        target: NotificationService
        function onDndChanged() {
            if (!win.armed) return
            if (NotificationService.dnd) win.say("FOCUS", true, qsTr("ON · notifications quiet"))
            else win.say("FOCUS", false, qsTr("OFF · notifications back"))
        }
    }
    Timer { interval: 1500; running: true; onTriggered: win.armed = true }
    Connections {
        target: AudioService
        function onVolumeChanged() { if (win.armed && !win.volumeShown) win.show("VOL", AudioService.volume, AudioService.muted) }
        function onMutedChanged() { if (win.armed && !win.volumeShown) win.show("VOL", AudioService.volume, AudioService.muted) }
    }
    Connections {
        target: BrightnessService
        function onBrightnessChanged() { if (win.armed && win.kind === "LUM" && hideTimer.running) win.value = BrightnessService.brightness }
    }

    AdaptiveContainer {
        id: osdBox
        anchors.fill: parent
        barId: "top"
        fillMode: "solid"
        panelOpacity: 0.96
        Row {
            id: osdRow
            x: win.pad; anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Text { text: win.muted ? "MUTE" : win.kind; width: win.message ? implicitWidth : 30; anchors.verticalCenter: parent.verticalCenter
                   color: win.muted ? Theme.muted : Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
            Text { visible: win.message !== ""; text: win.message; anchors.verticalCenter: parent.verticalCenter
                   color: win.messageOn ? Theme.nominal : Theme.textSecondary; font.family: Theme.font
                   font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
            SegmentedMeter {
                visible: win.message === ""
                width: 150; height: 8; anchors.verticalCenter: parent.verticalCenter
                segments: 20; value: Math.min(1, win.value)
                variant: win.value > 1 ? "warning" : "signal"
                opacity: win.muted ? 0.35 : 1
            }
            Text { visible: win.message === ""; text: Math.round(win.value * 100) + "%"; anchors.verticalCenter: parent.verticalCenter
                   color: win.muted ? Theme.muted : Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures
                   font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
        }
    }
}
