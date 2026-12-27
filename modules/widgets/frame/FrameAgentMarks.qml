pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// FrameAgentMarks — what stays of the agents when a window leaves their monitor no room: one short mark for each in the edge of
// the screen frame, at the monitor's home. Working ones are green, one that needs you is longer, in the accent, and beats.
Item {
    id: root
    required property var agents
    required property string edge
    required property real at
    required property var opening
    required property size area
    readonly property bool flat: edge === "top" || edge === "bottom"
    readonly property real plate: edge === "top" ? opening[1] : edge === "bottom" ? area.height - opening[3] : edge === "left" ? opening[0] : area.width - opening[2]
    readonly property real thick: Math.max(2, Math.min(4, plate - 5))
    readonly property real off: Math.min(plate / 2, 6)           // from the opening's edge to the middle of a mark
    readonly property var lengths: agents.map(a => a.state === "needs" || a.state === "fault" ? 20 : 11)
    readonly property real whole: lengths.reduce((n, l) => n + l + 6, -6)
    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("%1 agents, %2 need you").arg(agents.length).arg(agents.filter(a => a.state === "needs").length)

    Repeater {
        model: root.agents.length
        Rectangle {
            id: mark
            required property int index
            readonly property string beat: root.agents[index]?.state ?? ""
            readonly property real len: root.lengths[index] ?? 0
            readonly property real along: root.at - root.whole / 2 + root.lengths.slice(0, index).reduce((n, l) => n + l + 6, 0)
            readonly property real across: root.edge === "top" ? root.opening[1] - root.off : root.edge === "bottom" ? root.opening[3] + root.off
                : root.edge === "left" ? root.opening[0] - root.off : root.opening[2] + root.off
            x: root.flat ? along : across - width / 2
            y: root.flat ? across - height / 2 : along
            width: root.flat ? len : root.thick
            height: root.flat ? root.thick : len
            radius: root.thick / 2
            color: beat === "needs" ? Theme.signal : beat === "fault" ? Theme.warning : beat === "working" ? Theme.nominal : Theme.muted
            SequentialAnimation on opacity {
                running: root.visible && mark.beat === "needs" && !Theme.reducedMotion
                loops: Animation.Infinite
                onRunningChanged: if (!running) mark.opacity = 1
                NumberAnimation { to: 0.35; duration: Theme.animMs(420); easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: Theme.animMs(280); easing.type: Easing.InOutSine }
                PauseAnimation { duration: Theme.animMs(500) }
            }
        }
    }
}
