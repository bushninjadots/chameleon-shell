pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services

// StepGauge — the line of a step that measures something (StepHost places it): always one unbroken line. `show`:
//   battery | volume | cpu | song | day | part   it fills up (part: the given `part`, 0..1)
//   workspaces  the lit part slides to the workspace you are on (a bar whose step cannot follow the workspaces itself)
// Each source is only read while it is shown.
Item {
    id: root
    property string show: ""
    property bool vertical: false
    property var screen: null
    property color lineColor: Theme.rim
    property real part: -1
    property bool warn: false

    readonly property real pct: Math.max(0, Math.min(1, show === "battery" ? BatteryWatch.pct
        : show === "volume" ? (AudioService.muted ? 0 : AudioService.volume)
        : show === "cpu" ? SystemStats.cpu
        : show === "song" ? MprisService.progress
        : show === "day" ? dayPart : show === "part" ? part : 1))
    property real dayPart: 0
    Timer {
        interval: 60000; repeat: true; triggeredOnStart: true; running: root.visible && root.show === "day"
        onTriggered: { const d = new Date(); root.dayPart = (d.getHours() * 60 + d.getMinutes()) / 1440 }
    }
    readonly property bool spaces: show === "workspaces"
    // nothing to measure (no battery, nothing playing): no line, never an empty or made-up gauge
    readonly property bool known: show === "battery" ? BatteryWatch.present : show === "song" ? MprisService.hasPlayer && MprisService.length > 0
        : show === "volume" ? AudioService.sink !== null : show === "part" ? part >= 0 : ["cpu", "day"].indexOf(show) >= 0
    readonly property bool low: warn || (show === "battery" && known && BatteryWatch.discharging && pct < 0.2)
    readonly property color solid: Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 1)
    readonly property color litColor: spaces ? Theme.signal : show === "battery" && !BatteryWatch.discharging ? Theme.nominal : solid

    readonly property int activeId: { const m = spaces && screen ? Hyprland.monitorFor(screen) : null; return m && m.activeWorkspace ? m.activeWorkspace.id : 1 }
    readonly property var ids: {
        if (!spaces) return []
        const out = [1, 2, 3, 4]
        for (const w of Hyprland.workspaces.values) if (w.id > 0 && out.indexOf(w.id) < 0) out.push(w.id)
        return out.sort((a, b) => a - b)
    }
    readonly property real along: vertical ? height : width
    readonly property real litLen: spaces ? along / Math.max(1, ids.length) : along * pct
    property real litAt: spaces ? Math.max(0, ids.indexOf(activeId)) * litLen : vertical ? along - litLen : 0    // a side bar fills upwards
    Behavior on litAt { enabled: root.spaces; NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    // read a source only while it is on show
    property string _held: ""
    readonly property string wants: visible ? show : ""
    onWantsChanged: hold(wants)
    Component.onCompleted: hold(wants)
    Component.onDestruction: hold("")
    function hold(what) {
        if (_held === what) return
        if (_held === "cpu") SystemStats.users = Math.max(0, SystemStats.users - 1)
        if (_held === "song") MprisService.users = Math.max(0, MprisService.users - 1)
        _held = what
        if (what === "cpu") SystemStats.users++
        if (what === "song") MprisService.users++
    }

    // a dark slot behind it, so it reads on a bright wallpaper as well
    Rectangle { visible: root.known || root.spaces; anchors.fill: parent; anchors.margins: -1; radius: 1; color: Theme.base; opacity: 0.85 }
    Rectangle { visible: root.known || root.spaces; anchors.fill: parent; color: Theme.muted; opacity: 0.45 }
    Item {
        visible: root.known || root.spaces
        x: root.vertical ? 0 : root.litAt; y: root.vertical ? root.litAt : 0
        width: root.vertical ? root.width : root.litLen; height: root.vertical ? root.litLen : root.height
        clip: root.low
        Rectangle { visible: !root.low; anchors.fill: parent; antialiasing: true; color: root.litColor }
        // under 20 % the lit part is striped as well as amber (a fault never speaks by colour alone)
        Repeater {
            model: root.low ? Math.ceil(root.litLen / 6) : 0
            Rectangle { required property int index; color: Theme.warning; x: root.vertical ? 0 : index * 6; y: root.vertical ? index * 6 : 0; width: root.vertical ? root.width : 4; height: root.vertical ? 4 : root.height }
        }
    }
}
