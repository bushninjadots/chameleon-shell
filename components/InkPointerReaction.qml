import QtQuick
import qs.services

// InkPointerReaction — subtle, zero-idle-cost pointer-proximity wash + accent rail for Inkform rows.
Item {
    id: root
    property bool active: false
    property bool selected: false
    property real radius: Theme.corner(4)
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

    // a soft accent sheen that follows the pointer along the row; clipped to the row, driven by the HoverHandler (no timer)
    Item {
        anchors.fill: parent
        clip: true
        visible: sheen.opacity > 0
        Rectangle {
            id: sheen
            width: Math.min(180, parent.width * 0.65)
            height: parent.height
            x: Math.round(Math.max(-width * 0.25, Math.min(parent.width - width * 0.75, hh.point.position.x - width / 2)))
            opacity: hh.hovered ? 0.14 : 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0) }
                GradientStop { position: 0.5; color: Theme.prismPrimary }
                GradientStop { position: 1; color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0) }
            }
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
        }
        Rectangle {
            width: Math.min(120, parent.width * 0.45); height: 1
            x: Math.round(Math.max(-width * 0.25, Math.min(parent.width - width * 0.75, hh.point.position.x - width / 2)))
            opacity: hh.hovered ? 0.52 : 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0) }
                GradientStop { position: 0.5; color: Theme.prismPrimary }
                GradientStop { position: 1; color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0) }
            }
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
        }
    }
}
