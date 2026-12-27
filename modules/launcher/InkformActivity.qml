pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// Freeze shader clocks on the last rendered frame until the next interaction.
Item {
    id: activity
    required property Item stage
    property bool advancing: false
    property bool busy: false                  // something is still on its way: rest once it has landed
    anchors.fill: parent
    enabled: stage.shown && !stage.emptyMatches && Theme.motionSpeed > 0
    function wake() {
        if (!enabled) return
        advancing = true
        settle.restart()
    }
    onEnabledChanged: { if (enabled) wake(); else { settle.stop(); advancing = false } }
    Component.onCompleted: wake()
    Timer { id: settle; interval: Math.max(1050, Theme.animMs(560)); onTriggered: if (activity.busy) restart(); else activity.advancing = false }
    // On the stage itself, not on this covering item: on Qt 6.12 a HoverHandler on an item stacked above the canvas
    // starves every hover handler below it (blocking: false or not), so the ink field never saw the pointer. An
    // ancestor's handler sees the same motion (rows included) and leaves the canvas's own HoverHandler hovered.
    HoverHandler {
        parent: activity.stage
        enabled: activity.enabled
        blocking: false
        onHoveredChanged: activity.wake()
        // Qt can resend the same hover point when the scene redraws.
        readonly property point cursor: point.position
        onCursorChanged: if (hovered) activity.wake()
    }
    Connections {
        target: activity.stage
        function onActiveItemChanged() { activity.wake() }
        function onCurIdxChanged() { activity.wake() }
    }
    Connections {
        target: activity.stage.resultList
        function onContentYChanged() { activity.wake() }
    }
}
