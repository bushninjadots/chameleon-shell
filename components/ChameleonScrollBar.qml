import QtQuick
import QtQuick.Templates as T
import qs.services

// ChameleonScrollBar — minimal auto-fading scrollbar wired to Chameleon Theme tokens (adapted from qmlcn).
T.ScrollBar {
    id: bar

    property real thickness: 4
    property color tint: Theme.textSecondary

    implicitWidth: thickness + 4
    implicitHeight: thickness + 4
    padding: Theme.spaceXxs
    hoverEnabled: true
    policy: T.ScrollBar.AsNeeded
    minimumSize: orientation === Qt.Horizontal ? height / Math.max(1, width) : width / Math.max(1, height)
    visible: policy !== T.ScrollBar.AlwaysOff && size < 1

    contentItem: Rectangle {
        implicitWidth: bar.thickness
        implicitHeight: bar.thickness
        radius: bar.thickness / 2
        color: Qt.rgba(bar.tint.r, bar.tint.g, bar.tint.b, bar.pressed ? 0.72 : (bar.hovered ? 0.52 : 0.34))
        opacity: bar.policy === T.ScrollBar.AlwaysOn || bar.active || bar.hovered || bar.pressed ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(160) } }
    }
}
