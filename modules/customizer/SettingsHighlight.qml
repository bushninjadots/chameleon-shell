import QtQuick
import qs.services

// SettingsHighlight — the frame that flashes around the row a search landed on (SettingsPanel; lies in its Flickable).
Rectangle {
    id: root
    required property var flick
    z: 80; enabled: false; radius: Theme.corner(4)
    color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
    border.width: 1.5; border.color: Theme.signal
    opacity: 0; visible: opacity > 0.01
    property var targetItem: null
    Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 2 } width: 3; radius: width / 2; color: Theme.signal }
    function syncBounds() {
        if (!targetItem || !targetItem.visible) return
        const pos = targetItem.mapToItem(flick.contentItem, 0, 0)
        x = Math.max(0, pos.x - 4); y = Math.max(0, pos.y - 4)
        width = Math.min(flick.width - 4, Math.max(24, targetItem.width + 8))
        height = Math.max(18, targetItem.height + 8)
    }
    function highlight(item) { targetItem = item; syncBounds(); highlightSeq.restart() }
    function clear() { highlightSeq.stop(); opacity = 0; targetItem = null }
    Timer { interval: 80; repeat: true; running: root.visible && root.targetItem !== null; onTriggered: root.syncBounds() }
    SequentialAnimation {
        id: highlightSeq
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "opacity"; to: 0.58; duration: Theme.animMs(260); easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "opacity"; to: 1.0; duration: Theme.animMs(260); easing.type: Easing.InOutSine }
        PauseAnimation { duration: Theme.animMs(1800) || 1800 }   // a reading hold: kept under reduced motion
        NumberAnimation { target: root; property: "opacity"; to: 0.0; duration: Theme.animMs(650); easing.type: Easing.OutCubic }
        ScriptAction { script: root.targetItem = null }
    }
}
