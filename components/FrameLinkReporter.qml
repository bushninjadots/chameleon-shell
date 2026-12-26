import QtQuick
import qs.services

// FrameLinkReporter — tells the moving screen frame (FrameMusicLayer) what touches it on this bar's edge: Ui.frameLinks.
// `value` null = nothing there. Reported while the frame can move, and for a panel on a bar
// that is part of the frame (ScreenBezelLayer opens its line there), so other bars pay nothing.
QtObject {
    id: rep
    required property var bar
    required property string part       // "popout" | "bento": { x0, x1, edge, reach, amount }, edge = how far from the screen's edge the panel hangs | "notch" = a pop-up the notch grew into (reach 0: the frame itself is its ground; still: the frame does not swell there; grown: px a floating bar grew by) | "bar"
    property var value: null
    readonly property bool wanted: Boolean(bar && bar.outputName && ((ShellState.geometry.frameMusic || {}).enabled === true || part !== "bar" && bar.bezelMerged === true))
    readonly property string barKey: bar ? (bar.outputName || "") + ":" + (bar.barId || "") : ""
    readonly property var live: wanted ? value : null
    onLiveChanged: Ui.setFrameLink(barKey, part, live)
    Component.onCompleted: Ui.setFrameLink(barKey, part, live)
    Component.onDestruction: Ui.setFrameLink(barKey, part, null)
}
