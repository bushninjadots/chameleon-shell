pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.inkwell
import qs.modules.inkline

// Osd — volume / brightness / FOCUS Inkform floating pill (VOL/LUM segmented meter + LineIcon + smooth slide/fade).
PanelWindow {
    id: win
    property string kind: "VOL"
    property real value: 0
    property bool muted: false
    property bool armed: false
    property real lum: -1
    property string message: ""
    property bool messageOn: false
    readonly property bool volumeShown: Ui.islandPopup.indexOf(".volume#") >= 0 || ActivityService.ownsVolume || InkwellState.showsVolume
    property real openT: hideTimer.running ? 1 : 0
    Behavior on openT { NumberAnimation { duration: Theme.animMs(150); easing.type: Easing.OutCubic } }

    visible: hideTimer.running || openT > 0.01
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors.bottom: true
    readonly property real room: Shadows.room      // around the panel, for its shadow
    margins.bottom: ShellState.bottomBarReservedHeight + 48 - room
    readonly property real pad: Math.max(12, Math.min(osdBox.effRadius, 19))
    implicitWidth: Math.max(264, Math.ceil(osdRow.implicitWidth + pad * 2)) + 2 * room
    implicitHeight: 38 + 2 * room
    mask: Region { item: osdBox }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    function show(kind, value, muted) { if (InklineState.takeLevel(kind, value, muted)) return; win.message = ""; win.kind = kind; win.value = value; win.muted = !!muted; hideTimer.interval = 1300; hideTimer.restart() }
    function say(kind, on, text) { win.kind = kind; win.messageOn = on; win.message = text; win.muted = false; hideTimer.interval = 2200; hideTimer.restart() }
    readonly property var names: ({ VOL: qsTr("Volume"), LUM: qsTr("Brightness"), FOCUS: qsTr("Do not disturb"), COPY: qsTr("Copied"), SAFE: qsTr("Bar"), NOTE: qsTr("Note"),
        MIC: qsTr("Microphone"), KBD: qsTr("Keyboard light"), CAPS: qsTr("Caps lock"), NUM: qsTr("Num lock"), KEYMAP: qsTr("Keyboard") })
    // muted or not, the meter stays where it is
    TextMetrics { id: names; font { family: Theme.fontDisplay; pixelSize: Theme.sizeRead; weight: Font.Bold } text: win.kind === "VOL" ? win.names.VOL : "" }
    function iconName() {
        if (win.kind === "LUM") return "sun"
        if (win.kind === "FOCUS") return "bell"
        if (win.kind === "COPY") return "check"
        if (win.kind === "SAFE") return "shield"
        if (win.kind === "NOTE") return "pen"
        if (win.kind === "MIC") return win.messageOn ? "mic" : "micOff"
        if (win.kind === "KBD" || win.kind === "CAPS" || win.kind === "NUM" || win.kind === "KEYMAP") return "keyboard"
        return win.muted ? "volMute" : "vol"
    }
    Timer { id: hideTimer; interval: 1300 }
    Connections {
        target: InputWatchService
        function onOsdRequested(kind, value, active, text) {
            if (kind === "KBD") win.show("KBD", value, !active)
            else win.say(kind, active, text)
        }
    }
    Connections {
        target: NotificationService
        function onDndChanged() {
            if (!win.armed) return
            if (NotificationService.dnd) win.say("FOCUS", true, qsTr("On"))
            else win.say("FOCUS", false, qsTr("Off"))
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
            if (isNaN(v)) return
            const nv = Math.max(0, Math.min(1, v / 100)), changed = nv !== win.lum
            win.lum = nv
            if (win.armed && changed) win.show("LUM", nv, false)
        }
    }

    PanelShadows { part: "notes" }
    Item {
        anchors { fill: parent; margins: win.room }
        transform: Translate { y: Theme.reducedMotion ? 0 : (1 - win.openT) * 8 }

        Rectangle {
            anchors.fill: parent
            radius: Math.max(8, Math.min(osdBox.effRadius, height / 2))
            color: Theme.base
        }
        AdaptiveContainer {
            id: osdBox; casts: true
            anchors.fill: parent
            barId: "top"
            radius: Math.max(8, inh("cornerRadius", 8))
            fillMode: inh("fill", Hypr.blurEnabled ? "glass" : "solid") === "none" ? "glass" : inh("fill", Hypr.blurEnabled ? "glass" : "solid")
            panelOpacity: inh("opacity", Hypr.blurEnabled ? 0.84 : 0.94)
            Row {
                id: osdRow
                x: win.pad; anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Rectangle {
                    width: 24; height: 24; radius: Theme.corner(6); anchors.verticalCenter: parent.verticalCenter
                    readonly property bool warnMic: win.kind === "MIC" && !win.messageOn
                    color: warnMic ? Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.16) : Theme.surface
                    border.width: 1; border.color: warnMic ? Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.55) : Theme.outline
                    LineIcon {
                        anchors.centerIn: parent; width: 12; height: 12
                        name: win.iconName()
                        color: parent.warnMic ? Theme.warning : (win.muted ? Theme.muted : Theme.text)
                    }
                }

                Text {
                    text: win.kind === "VOL" && win.muted ? qsTr("Muted") : win.names[win.kind] || win.kind
                    width: win.message ? undefined : Math.max(names.advanceWidth + 2, implicitWidth)
                    anchors.verticalCenter: parent.verticalCenter
                    color: (win.kind === "VOL" && win.muted) ? Theme.muted : Theme.text
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.sizeRead
                    font.weight: Font.Bold
                }
                Text {
                    visible: win.message !== ""
                    textFormat: Text.PlainText
                    text: win.message
                    anchors.verticalCenter: parent.verticalCenter
                    color: (win.kind === "MIC" && !win.messageOn) ? Theme.warning : (win.messageOn ? Theme.nominal : Theme.textSecondary)
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeRead
                    font.weight: Font.Bold
                }
                SegmentedMeter {
                    visible: win.message === ""
                    width: 170; height: 12; anchors.verticalCenter: parent.verticalCenter
                    segments: 20; value: Math.min(1, win.value)
                    variant: win.value > 1 ? "warning" : "signal"
                    opacity: win.muted ? 0.5 : 1
                }
                Text {
                    visible: win.message === ""
                    text: Math.round(win.value * 100) + "%"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 42; horizontalAlignment: Text.AlignRight
                    color: win.muted ? Theme.textSecondary : Theme.text
                    font.family: Theme.fontDisplay
                    font.features: Theme.fontFeatures
                    font.pixelSize: Theme.sizeMd
                    font.weight: Font.Bold
                }
            }
        }
    }
}
