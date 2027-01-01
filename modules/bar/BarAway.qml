import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "BarGeometry.js" as BarGeometry

// BarAway — a bar that hides altogether (bars.<id>.reveal.mode "none") lies past the screen's edge, keeps no room free and is no part
// of the frame. It slides out while something needs it (`held`: a panel, the keyboard, a message) and while the pointer is at its
// edge or on it. The pointer is felt by a window of its own along the edge, `reach` px deep: the bar's window takes no input then.
Item {
    id: away
    required property var bar                     // DynamicBar or SideRailBar
    property bool held: false
    property real corner0: 0                      // free at the strip's ends, for the corner pieces
    property real corner1: 0
    property real span: 0                         // how far the bar goes to be out of sight
    property real rim: 0                          // from the screen's edge to where the bar begins
    readonly property var cfg: bar.cfg.reveal || ({})
    readonly property bool hides: BarGeometry.hidesAway(bar.cfg)
    readonly property bool byPointer: cfg.byPointer !== false
    readonly property real reach: Math.max(1, Math.min(80, BarGeometry.numberOr(cfg.reach, 8)))
    readonly property string edge: bar.edge
    readonly property bool flat: edge === "top" || edge === "bottom"

    readonly property bool near: hides && (strip.item && strip.item.felt || over.hovered)
    property bool called: false                   // the pointer brought it out
    readonly property bool out: !hides || held || called
    property real frac: out ? 1 : 0
    Behavior on frac { NumberAnimation { duration: away.out ? Theme.animPanel : Theme.animMove; easing.type: away.out ? Easing.OutCubic : Easing.InCubic } }
    readonly property real shift: Math.round((1 - frac) * span) * (edge === "top" || edge === "left" ? -1 : 1)
    readonly property bool still: bar.contentItem.x === 0 && bar.contentItem.y === 0      // at its place: its islands take input again
    readonly property Region mask: Region {}

    onNearChanged: {
        if (near) { closing.stop(); if (!called && (byPointer || out)) opening.restart() }
        else { opening.stop(); if (called) closing.restart() }
    }
    onHidesChanged: if (!hides) called = false
    Timer { id: opening; interval: Math.max(1, BarGeometry.numberOr(away.cfg.openDelayMs, 60)); onTriggered: away.called = away.near }
    Timer { id: closing; interval: Math.max(100, BarGeometry.numberOr(away.cfg.closeDelayMs, 650)); onTriggered: if (!away.near) away.called = false }

    Binding { target: away.bar.contentItem; property: "x"; value: away.flat ? 0 : away.shift }
    Binding { target: away.bar.contentItem; property: "y"; value: away.flat ? away.shift : 0 }
    HoverHandler { id: over; parent: away.bar.contentItem; enabled: away.hides }

    LazyLoader {
        id: strip
        active: away.hides && away.byPointer && away.bar.visible && !Ui.editMode
        PanelWindow {
            readonly property alias felt: feel.hovered
            // while the bar is out only the gap before it: its own buttons get the pointer. The window keeps its size: one at the right
            // or the bottom that shrinks under a resting pointer loses it
            readonly property real deep: away.out ? away.rim : away.rim + away.reach
            mask: Region {
                x: away.edge === "right" ? width0 - width : 0; y: away.edge === "bottom" ? height0 - height : 0
                width: away.flat ? width0 : deep; height: away.flat ? deep : height0
            }
            readonly property real width0: width
            readonly property real height0: height
            screen: away.bar.screen
            anchors { top: away.edge !== "bottom"; bottom: away.edge !== "top"; left: away.edge !== "right"; right: away.edge !== "left" }
            margins { left: away.flat ? away.corner0 : 0; right: away.flat ? away.corner1 : 0; top: away.flat ? 0 : away.corner0; bottom: away.flat ? 0 : away.corner1 }
            implicitWidth: away.rim + away.reach; implicitHeight: away.rim + away.reach
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "chameleon-bar-edge"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            Item { anchors.fill: parent; HoverHandler { id: feel } }
        }
    }
}
