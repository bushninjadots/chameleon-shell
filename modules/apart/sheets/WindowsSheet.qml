pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.overview.room
import qs.modules.apart.hands
import "../ApartMath.js" as AM

// WindowsSheet — the windows of the workspace you are on, as they lie. Beside its words the same windows lie as the layout,
// the gaps and the corners would put them, so every change shows at once; with none open, empty ones stand in.
Item {
    id: root
    property var sheet: null
    clip: layoutName === "scrolling" && sheet !== null && sheet.mine       // its strip goes on past the screen
    readonly property var monitor: Hyprland.monitors.values.find(m => root.sheet && m.name === root.sheet.stage.panel.outputName) || Hyprland.focusedMonitor
    readonly property string hint: qsTr("Pull a dot: %1").arg([plan.length > 1 ? qsTr("the gaps") : Hypr.perimeterManaged ? "" : qsTr("the gap at the edge"), qsTr("the corners"),
        layoutName === "master" && plan.length > 1 ? qsTr("the big window") : layoutName === "scrolling" ? qsTr("a new column") : ""].filter(t => t).join(", ")) + "."
    readonly property int ws: monitor?.activeWorkspace?.id ?? Hypr.activeWorkspace?.id ?? 0
    readonly property var real: (Hypr.clients || []).filter(c => c && c.mapped !== false && !c.hidden && c.workspace && c.workspace.id === ws && c.size && c.size[0] > 8)
        .map(c => ({ addr: String(c.address), cls: String(c.class || ""), title: String(c.title || ""), x: c.at[0] - (monitor?.x ?? 0), y: c.at[1] - (monitor?.y ?? 0), w: c.size[0], h: c.size[1], front: (c.focusHistoryID ?? 1) === 0 }))
    readonly property var deco: (ShellState.hypr || {}).decoration || ({})
    readonly property int gapsIn: Number(Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top")) || 0
    readonly property int gapsOut: Number(Hypr.baselineGaps) || 0
    readonly property int rounding: Number(Hypr.decorationValue("rounding", 4)) || 0
    readonly property string layoutName: (ShellState.hypr || {}).layout || "dwindle"
    readonly property real column: Number(((ShellState.hypr || {}).scrolling || {}).column_width) || 0.65
    readonly property real main: Number(((ShellState.hypr || {}).master || {}).mfact) || 0.55
    readonly property string side: ((ShellState.hypr || {}).master || {}).orientation || "left"
    readonly property real roomW: width - ShellState.bezelCutLeft - ShellState.bezelCutRight - 2 * gapsOut
    readonly property real roomH: height - ShellState.topBarReservedHeight - ShellState.bottomBarReservedHeight - 2 * gapsOut
    readonly property bool model: real.length === 0 || (sheet !== null && sheet.mine)
    readonly property var plan: AM.tiles(layoutName, {
        w: width, h: height, inner: gapsIn, outer: gapsOut,
        top: ShellState.topBarReservedHeight, bottom: ShellState.bottomBarReservedHeight, left: ShellState.bezelCutLeft, right: ShellState.bezelCutRight,
        column: column, main: main, side: side
    }, model && real.length > 1 ? real.length : real.length === 0 ? 3 : 1)
    readonly property var order: real.slice().sort((a, b) => a.x - b.x || a.y - b.y)
    readonly property point closeAt: { const r = plan[0]; return r && width > 0 ? Qt.point(Math.max(0, r.x) / width, Math.max(0, r.y) / height) : Qt.point(0, 0) }     // a corner of a window
    readonly property int count: model ? plan.length : real.length
    // a new speed, or animations turned on: the windows open once more, as fast as they will on the desktop
    readonly property var moves: (ShellState.hypr || {}).animations || ({})
    readonly property string pace: moves.enabled === false ? "" : String(Number(moves.speed) || 1)
    property real arrive: 1
    onPaceChanged: if (pace && sheet && sheet.mine) opens.restart()
    NumberAnimation { id: opens; target: root; property: "arrive"; from: 0; to: 1; duration: Theme.animMs(100 * Math.max(1, Math.round(5 / Math.max(0.3, Math.min(2, Number(root.pace) || 1))))); easing.type: Easing.OutCubic; onStopped: root.arrive = 1 }

    Repeater {
        model: root.count
        Item {
            id: win
            required property int index
            readonly property var of: root.order[index] || null
            readonly property var r: root.model ? root.plan[index] : of
            readonly property bool front: of ? of.front || root.order.length === 1 : index === 0
            x: r ? r.x : 0; y: r ? r.y : 0; width: r ? r.w : 0; height: r ? r.h : 0
            Behavior on x { enabled: root.model && root.sheet?.stage?.standing !== false; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
            Behavior on y { enabled: root.model && root.sheet?.stage?.standing !== false; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
            scale: 1 - 0.13 * (1 - root.arrive); opacity: root.arrive
            SoftShadow { spec: Shadows.windowsOn ? Shadows.windows : null; of: Qt.rect(0, 0, win.width, win.height); radius: root.rounding }
            WindowBlur { anchors.fill: parent; at: Qt.point(win.x, win.y); screenSize: Qt.size(root.width, root.height); rounding: root.rounding }
            Rectangle {
                anchors.fill: parent
                radius: root.rounding; antialiasing: true
                color: win.of ? Theme.elevated : Qt.alpha(Theme.surface, 0.7)
                opacity: Number((win.front ? root.deco.active_opacity : root.deco.inactive_opacity) ?? 1)
            }
            Loader {
                anchors { fill: parent; margins: 1 }
                active: win.of !== null
                opacity: Number((win.front ? root.deco.active_opacity : root.deco.inactive_opacity) ?? 1)
                sourceComponent: RoomPicture { addr: win.of.addr; cls: win.of.cls; shown: true }
            }
            Component {        // an empty one: a title and a few lines
                id: blank
                Column {
                    id: lines
                    spacing: 16
                    Repeater {
                        model: 7
                        Rectangle { required property int index; width: lines.width * [0.34, 0.8, 0.62, 0.74, 0.46, 0.68, 0.3][index]; height: index ? 8 : 14; radius: height / 2; antialiasing: true; color: Qt.alpha(Theme.text, index ? 0.13 : 0.32) }
                    }
                }
            }
            Loader { x: 28; y: 26; width: win.width - 56; active: !win.of; sourceComponent: blank }
            WindowTrim { anchors.fill: parent; front: win.front; rounding: root.rounding; gapsIn: root.gapsIn; cls: win.of ? win.of.cls : ""; clearAbove: win.y - ShellState.topBarReservedHeight; px: root.sheet ? root.sheet.px : 1 }
            Rectangle { anchors.fill: parent; visible: root.deco.dim_inactive === true && !win.front; radius: root.rounding; color: Qt.rgba(0, 0, 0, Number(root.deco.dim_strength ?? 0.2)) }
        }
    }
    Loader { anchors.fill: parent; active: root.sheet !== null && root.sheet.mine; sourceComponent: WindowsHands { sheet: root.sheet; desk: root } }
}
