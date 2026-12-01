import QtQuick
import qs.services

// BarWell — 24px uniform pill/well host for bar modules.
// Inside islands/pills it drops redundant inner borders and uses tonal tint shifts (border appears only on
// active/focused/fault states). On notch/full/frameless bars it draws crisp 1px hairlines.
Rectangle {
    id: well

    property var mod: null
    property bool active: false
    property bool fault: false
    property bool hovered: false
    property bool pressed: false
    property bool focused: false
    property real padX: 8
    default property alias content: inner.data

    readonly property bool inIsland: well.mod && well.mod.bar
        ? (well.mod.bar.shape === "islands" || well.mod.bar.shape === "pill") : false
    readonly property color accent: well.mod && well.mod.accentName ? well.mod.accentColor : Theme.signal
    readonly property real contentW: inner.children.length > 0
        ? Math.max(0, Number(inner.children[0].implicitWidth) || Number(inner.children[0].width) || 0) : 0

    height: 24
    implicitHeight: 24
    implicitWidth: well.contentW > 0 ? Math.max(24, well.contentW + well.padX * 2) : 24
    radius: well.mod ? well.mod.wellRadius : 6
    scale: well.pressed && !Theme.reducedMotion ? 0.97 : 1.0
    color: well.pressed
        ? (well.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16) : Theme.elevated)
        : (well.active || well.hovered)
        ? (well.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : Theme.elevated)
        : (well.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.065) : Theme.surface)
    border.width: (well.fault || well.active || well.focused || !well.inIsland) ? 1 : 0
    border.color: well.fault ? Theme.warning : (well.active || well.focused) ? well.accent : Theme.hairline
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
    Behavior on scale { NumberAnimation { duration: Theme.animMs(100); easing.type: Easing.OutCubic } }

    Item {
        id: inner
        anchors.centerIn: parent
        width: well.contentW
        height: 24
    }
}
