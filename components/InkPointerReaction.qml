import QtQuick
import qs.services

// InkPointerReaction — subtle, zero-idle-cost pointer-proximity wash + accent rail for Inkform rows.
Item {
    id: root
    property bool active: false
    property bool selected: false
    property real radius: 4
    property color accent: Theme.signal
    property bool showRail: true
    readonly property bool lit: active || selected || hh.hovered

    anchors.fill: parent
    z: -1
    Accessible.ignored: true

    HoverHandler {
        id: hh
        enabled: root.visible && !Theme.reducedMotion
        blocking: false
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.elevated
        opacity: root.selected ? 0.85 : (root.lit ? 0.55 : 0.0)
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    }

    Rectangle {
        visible: root.showRail
        width: 2
        height: Math.max(8, parent.height - 10)
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        radius: 1
        color: root.accent
        opacity: root.selected ? 1.0 : (root.lit ? 0.45 : 0.0)
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    }
}
