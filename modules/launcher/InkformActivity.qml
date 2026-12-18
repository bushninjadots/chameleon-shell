pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// Freeze shader clocks on the last rendered frame until the next interaction.
Item {
    id: activity
    required property Item stage
    property bool advancing: false
    anchors.fill: parent
    z: 1 // Observe motion above row mouse areas without taking their clicks.
    enabled: stage.shown && !stage.emptyMatches && Theme.motionSpeed > 0
    function wake() {
        if (!enabled) return
        advancing = true
        settle.restart()
    }
    onEnabledChanged: { if (enabled) wake(); else { settle.stop(); advancing = false } }
    Component.onCompleted: wake()
    Timer { id: settle; interval: Math.max(1050, Theme.animMs(560)); onTriggered: activity.advancing = false }
    HoverHandler {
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
