pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services

// StepGauge — the lit line that sits in the stepped border's recess, and what it can show (`stepShow`):
//   line        a plain line (default)
//   workspaces  one piece per workspace: the one you are on, the ones with windows, the empty ones
//   battery | volume | cpu | song | day   ten pieces that fill up
// AdaptiveContainer places it on the edge that faces the desktop. Each source is only read while it is shown.
Item {
    id: root
    property string show: "line"
    property bool vertical: false
    property var screen: null
    property color lineColor: Theme.rim

    readonly property real pct: show === "battery" ? BatteryWatch.pct
        : show === "volume" ? (AudioService.muted ? 0 : AudioService.volume)
        : show === "cpu" ? SystemStats.cpu
        : show === "song" ? MprisService.progress
        : show === "day" ? dayPart : 1
    property real dayPart: 0
    Timer {
        interval: 60000; repeat: true; triggeredOnStart: true; running: root.visible && root.show === "day"
        onTriggered: { const d = new Date(); root.dayPart = (d.getHours() * 60 + d.getMinutes()) / 1440 }
    }
    readonly property bool spaces: show === "workspaces"
    // nothing to measure (no battery, nothing playing): the plain line, never an empty or made-up gauge
    readonly property bool known: show === "battery" ? BatteryWatch.present : show === "song" ? MprisService.hasPlayer && MprisService.length > 0
        : show === "volume" ? AudioService.sink !== null : ["cpu", "day"].indexOf(show) >= 0
    readonly property bool plain: !spaces && !known
    readonly property bool low: show === "battery" && known && BatteryWatch.discharging && pct < 0.2
    readonly property color litColor: show === "battery" && !BatteryWatch.discharging ? Theme.nominal : Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 1)

    readonly property int activeId: { const m = spaces && screen ? Hyprland.monitorFor(screen) : null; return m && m.activeWorkspace ? m.activeWorkspace.id : 1 }
    readonly property var ids: {
        if (!spaces) return []
        const out = [1, 2, 3, 4]
        for (const w of Hyprland.workspaces.values) if (w.id > 0 && out.indexOf(w.id) < 0) out.push(w.id)
        return out.sort((a, b) => a - b).slice(0, 12)
    }
    readonly property var busy: {
        const m = ({})
        if (spaces) for (const w of Hyprland.workspaces.values) if (w.toplevels && w.toplevels.values.length > 0) m[w.id] = true
        return m
    }
    readonly property int pieces: plain ? 1 : spaces ? ids.length : 10
    readonly property real along: vertical ? height : width
    readonly property real gap: along / pieces >= 6 ? 2 : 1
    readonly property real piece: (along - gap * (pieces - 1)) / pieces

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

    // a dark slot behind the line, so it reads on a bright wallpaper as well
    Rectangle { anchors.fill: parent; anchors.margins: -1; radius: 1; color: Theme.base; opacity: 0.85 }
    Repeater {
        model: root.pieces
        Rectangle {
            id: seg
            required property int index
            readonly property int wsId: root.spaces ? root.ids[index] ?? 0 : 0
            readonly property bool here: root.spaces && wsId === root.activeId
            x: root.vertical ? 0 : index * (root.piece + root.gap)
            y: root.vertical ? index * (root.piece + root.gap) : 0
            width: root.vertical ? root.width : root.piece
            height: root.vertical ? root.piece : root.height
            antialiasing: true
            color: here ? Theme.signal : root.spaces ? (root.busy[wsId] ? Theme.text : Theme.muted) : root.plain ? root.litColor : Theme.muted
            opacity: root.plain || here ? 1 : root.spaces ? (root.busy[wsId] ? 0.85 : 0.45) : 0.45
            Behavior on color { ColorAnimation { duration: Theme.animMs(140) } }
        }
    }
    // the lit part, over the unlit pieces; on a side bar it fills from the bottom up
    Repeater {
        model: root.plain || root.spaces ? 0 : root.pieces
        Rectangle {
            required property int index
            readonly property int rank: root.vertical ? root.pieces - 1 - index : index
            readonly property real fill: Math.max(0, Math.min(1, root.pct * root.pieces - rank))
            readonly property real len: root.piece * fill
            // under 20 % the lit part is striped as well as amber (a fault never speaks by colour alone)
            visible: fill > 0
            x: root.vertical ? 0 : index * (root.piece + root.gap)
            y: root.vertical ? index * (root.piece + root.gap) + root.piece - len : 0
            width: root.vertical ? root.width : len
            height: root.vertical ? len : root.height
            antialiasing: true
            color: root.low ? "transparent" : root.litColor
            clip: root.low
            Repeater {
                model: root.low ? Math.ceil(root.piece / 4) : 0
                Rectangle { required property int index; color: Theme.warning; x: root.vertical ? 0 : index * 4; y: root.vertical ? index * 4 : 0; width: root.vertical ? root.width : 2; height: root.vertical ? 2 : root.height }
            }
        }
    }
}
