import QtQuick
import qs.services

// FrameNotchReporter (FR-07) — publishes a fused bar's live notch bays to Ui.frameNotches so this screen's
// ScreenBezelLayer can morph its cutout with the bar. Static motion (and a cleared map) falls back to
// ShellState's resting bays. The plate's reserved depth never follows: Hyprland's window gaps stay put while
// the drawn plate moves.
QtObject {
    id: rep
    required property string barKey     // "<output>:<barId>"
    required property var bays          // [{ pos, width, depth, slope, radius }] in bar-box coordinates
    property bool active: false

    readonly property var live: rep.active ? (rep.bays || []) : []
    onLiveChanged: Ui.setFrameNotches(rep.barKey, rep.live)
    Component.onCompleted: Ui.setFrameNotches(rep.barKey, rep.live)
    Component.onDestruction: Ui.setFrameNotches(rep.barKey, [])
}
