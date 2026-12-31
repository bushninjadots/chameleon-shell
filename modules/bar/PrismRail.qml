import QtQuick
import qs.services

// PrismRail — the thin line in the focus colour under a prism that is away from its first face, thicker while a face is pinned.
Rectangle {
    required property var prism
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
    width: prism.facePinned ? Math.max(24, parent.width * 0.42) : Math.max(16, parent.width * 0.22)
    height: prism.facePinned ? 2 : 1.5
    radius: 1
    z: 9
    color: Theme.signal
    opacity: prism.awayFromHome ? (prism.facePinned ? 0.9 : 0.5) : 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
    Behavior on width { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    Accessible.ignored: true
}
