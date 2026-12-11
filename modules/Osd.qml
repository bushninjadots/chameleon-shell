pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// Osd — volume / brightness popup (replaces halo's osd). Volume shows on any PipeWire change by itself.
// Brightness goes through ~/.config/hypr/backends/brightness.sh (the real backlight where the machine's hosts/*.lua names one,
// else software gamma for panels that ignore every backlight control), which saves the level in $XDG_STATE_HOME/brightness; that file is watched, so each step shows, held key included.
// Stays quiet about volume while the Volume island popup is open: that popup already shows the level.
// Compact strip at the bottom centre: label · segmented meter · value. Muted = muted colours, never amber.
// Focus (Do Not Disturb, Super+D / the DND tile / the FOCUS tag) shows a text strip instead: "FOCUS ON" / "FOCUS OFF".
PanelWindow {
    id: win
    property string kind: "VOL"
    property real value: 0
    property bool muted: false
    property bool armed: false               // ignore the values PipeWire reports at startup
    property real lum: -1                    // brightness.sh level 0..1 (-1 = not read yet)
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
    implicitWidth: Math.max(236, Math.ceil(osdRow.implicitWidth + pad * 2)); implicitHeight: 34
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
    function showLum() { lumFile.reload(); if (win.lum >= 0) win.show("LUM", win.lum, false) }
    FileView {
        id: lumFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/brightness"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const v = parseInt(text())
            if (isNaN(v)) return                  // the script truncates before it writes: skip the empty read
            const nv = Math.max(0, Math.min(1, v / 100)), changed = nv !== win.lum
            win.lum = nv
            if (win.armed && changed) win.show("LUM", nv, false)
        }
    }

    Rectangle {   // solid backdrop: the strip must read over any window or wallpaper (glass fills let games show through)
        anchors.fill: parent
        radius: Math.min(osdBox.effRadius, height / 2)
        color: Theme.base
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
                width: 170; height: 12; anchors.verticalCenter: parent.verticalCenter
                segments: 20; value: Math.min(1, win.value)
                variant: win.value > 1 ? "warning" : "signal"
                opacity: win.muted ? 0.5 : 1
            }
            Text { visible: win.message === ""; text: Math.round(win.value * 100) + "%"; anchors.verticalCenter: parent.verticalCenter
                   width: 40; horizontalAlignment: Text.AlignRight   // fixed width: the strip does not jump between 5% and 100%
                   color: win.muted ? Theme.textSecondary : Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures
                   font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
        }
    }
}
