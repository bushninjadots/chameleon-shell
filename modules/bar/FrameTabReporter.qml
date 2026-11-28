import QtQuick
import qs.services
import "BarGeometry.js" as BarGeometry

// FrameTabReporter (CHAM-27) — lives inside a TAB island (or the single bar box) and reports its live span to
// Ui.frameTabs, from which this screen's ScreenBezelLayer extrudes the tab out of its rim. The island draws no
// chassis of its own. Hover / event extension grows only the drawn tab (and the window holding it), never the
// resting depth, so Hyprland window gaps never reflow.
Item {
    id: rep
    required property string barKey     // "<output>:<barId>"
    required property string partId     // unique per island on this bar
    property var ov: ({})               // the island's module override (tabShape, tabExtend, tabExtendTo)
    property bool active: false
    property bool eventPeek: false      // the bar's notch event-peek signal (notifications, volume, music)
    property real x0: 0                 // span in bar-window x (the window spans the full output width)
    property real x1: 0
    property real restDepth: 30
    readonly property var bez: ShellState.bezelCfg
    readonly property string shape: ov.tabShape || bez.tabShoulder || "chamfer"
    readonly property string extend: ov.tabExtend || "off"
    readonly property real extendTo: BarGeometry.numberOr(ov.tabExtendTo, BarGeometry.numberOr(bez.tabExtendTo, 0) || restDepth + 22)

    anchors.fill: parent
    readonly property bool extending: active && !Ui.editMode && ((extend === "hover" && hover.hovered) || (extend === "event" && eventPeek))
    property real progress: extending ? 1 : 0
    Behavior on progress { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    readonly property real liveDepth: restDepth + Math.max(0, extendTo - restDepth) * progress
    readonly property var bay: active && x1 - x0 >= 16 ? BarGeometry.tabBay(Math.round(x0), Math.round(x1), Math.round(liveDepth), shape) : null

    HoverHandler { id: hover; enabled: rep.active && rep.extend === "hover" }
    onBayChanged: Ui.setFrameTab(barKey, partId, bay)
    Component.onDestruction: Ui.setFrameTab(barKey, partId, null)
}
