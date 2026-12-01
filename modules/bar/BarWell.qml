import QtQuick
import qs.services

// BarWell — 24px uniform pill/well host for bar modules.
// Inside islands/pills it drops redundant inner borders and uses tonal tint shifts (border appears only on
// active/focused/fault states). On notch/full/frameless bars it draws crisp 1px hairlines.
Rectangle {
    id: root

    property Module mod: null
    property bool active: false
    property bool fault: false
    property bool hovered: false
    property bool pressed: false
    property bool focused: false
    property real padX: 8
    default property alias content: inner.data

    readonly property bool inIsland: root.mod && root.mod.bar
        ? (root.mod.bar.shape === "islands" || root.mod.bar.shape === "pill") : false
    readonly property color accent: root.mod && root.mod.accentName ? root.mod.accentColor : Theme.signal
    readonly property real contentW: inner.children.length > 0
        ? Math.max(0, Number(inner.children[0].implicitWidth) || Number(inner.children[0].width) || 0) : 0

    height: 24
    implicitHeight: 24
    implicitWidth: root.contentW > 0 ? Math.max(24, root.contentW + root.padX * 2) : 24
    radius: root.mod ? root.mod.wellRadius : 6
    scale: root.pressed && !Theme.reducedMotion ? 0.97 : 1.0
    color: root.pressed
        ? (root.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16) : Theme.elevated)
        : (root.active || root.hovered)
        ? (root.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : Theme.elevated)
        : (root.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.065) : Theme.surface)
    border.width: (root.fault || root.active || root.focused || !root.inIsland) ? 1 : 0
    border.color: root.fault ? Theme.warning : (root.active || root.focused) ? root.accent : Theme.hairline
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
    Behavior on scale { NumberAnimation { duration: Theme.animMs(100); easing.type: Easing.OutCubic } }

    Item {
        id: inner
        anchors.centerIn: parent
        width: root.contentW
        height: 24
    }
}
