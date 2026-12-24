import QtQuick
import qs.services

// BarWell — 24px uniform pill/well host for bar modules.
// Inside islands/pills it drops redundant inner borders and uses tonal tint shifts (border appears only on
// active/focused/fault states). Frameless bars show content directly over the wallpaper.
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
    property alias underlay: bgSlot.data

    onPressedChanged: if (pressed && mod) mod.tipMuted = true

    readonly property bool vertical: root.mod ? root.mod.vertical : false
    readonly property bool frameless: root.mod?.unframed === true
    readonly property bool bare: root.mod ? root.mod.surfaceOwned === true : false
    readonly property real effectivePadX: root.mod && root.mod.surfaceOwned && !root.mod.splitIsland ? 0
        : root.mod && !root.mod.splitIsland && root.mod.padXOverride >= 0 ? root.mod.padXOverride : root.padX
    readonly property bool inIsland: root.mod && root.mod.bar
        ? (root.mod.bar.shape === "islands" || root.mod.bar.shape === "pill" || root.mod.bar.shape === "cutout") : false
    readonly property color accent: root.mod && root.mod.accentName ? root.mod.accentColor : Theme.signal
    readonly property Item _child: {
        for (let i = 0; i < inner.children.length; i++) {
            if (inner.children[i] && inner.children[i].visible) return inner.children[i]
        }
        return inner.children.length > 0 ? inner.children[0] : null
    }
    readonly property real contentW: _child ? Math.max(0, Number(_child.width > 0 ? _child.width : _child.implicitWidth) || 0) : 0
    readonly property real contentH: _child ? Math.max(0, Number(_child.height > 0 ? _child.height : _child.implicitHeight) || 0) : 0

    height: root.vertical ? implicitHeight : 24
    implicitHeight: root.vertical ? Math.round(root.contentH > 0 ? Math.max(26, root.contentH + 10) : 26) : 24
    implicitWidth: root.vertical
        ? Math.round(root.contentW > 0 ? Math.max(26, root.contentW + 8) : 26)
        : Math.round(root.contentW > 0 ? Math.max(24, root.contentW + root.effectivePadX * 2) : 24)
    radius: root.mod ? root.mod.wellRadius : 6
    scale: root.pressed && !Theme.reducedMotion ? 0.97 : 1.0
    color: (root.frameless || root.bare) ? "transparent" : root.wellColor
    property color wellColor: root.pressed
        ? (root.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16) : Theme.elevated)
        : (root.active || root.hovered)
        ? (root.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : Theme.elevated)
        : (root.inIsland ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.065) : Theme.surface)
    border.width: !root.frameless && !root.bare && (root.fault || root.active || root.focused || !root.inIsland) ? 1 : 0
    border.color: root.fault ? Theme.warning : (root.active || root.focused) ? root.accent : Theme.hairline
    // plain positions, not anchors: a module learns that it sits on a side rail only after loading, and an anchor that is
    // dropped then leaves the well where it was (a few pixels too high)
    x: root.vertical && parent ? Math.round((parent.width - width) / 2) : 0
    y: !root.vertical && parent ? Math.round((parent.height - height) / 2) : 0

    Behavior on wellColor { enabled: !root.frameless && !root.bare; ColorAnimation { duration: Theme.animMs(120) } }
    Behavior on scale { NumberAnimation { duration: Theme.animMs(100); easing.type: Easing.OutCubic } }

    Item {
        id: bgSlot
        visible: !root.frameless
        anchors.fill: parent
        z: 0
        clip: true
    }

    Item {
        id: inner
        z: 1
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        width: root.contentW
        height: root.contentH
    }

    Rectangle {
        visible: (root.frameless || root.bare) && (root.focused || root.fault || root.active)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: Math.min(12, parent.width)
        height: 1
        color: root.fault ? Theme.warning : root.accent
    }
}
