import QtQuick
import qs.services

// FrameLinkReporter — tells the moving screen frame (FrameMusicLayer) what touches it on this bar's edge: Ui.frameLinks.
// `value` null = nothing there. Only reported while the frame can move, so the bar pays nothing otherwise.
QtObject {
    id: rep
    required property var bar
    required property string part       // "popout" | "bento" | "bar"
    property var value: null
    readonly property bool wanted: Boolean(bar && bar.outputName && (ShellState.geometry.frameMusic || {}).enabled === true)
    readonly property string barKey: bar ? (bar.outputName || "") + ":" + (bar.barId || "") : ""
    readonly property var live: wanted ? value : null
    onLiveChanged: Ui.setFrameLink(barKey, part, live)
    Component.onCompleted: Ui.setFrameLink(barKey, part, live)
    Component.onDestruction: Ui.setFrameLink(barKey, part, null)
}
