import QtQuick
import QtQuick.Templates as T
import qs.services

// ChameleonScrollBar — a thin bar that shows itself while the list moves or the pointer is on it, and is gone when
// everything fits.
T.ScrollBar {
    id: bar

    property real thickness: 4
    property color tint: Theme.textSecondary
    readonly property real strength: pressed ? 0.72 : hovered ? 0.52 : 0.34
    readonly property bool awake: active || hovered || pressed || policy === T.ScrollBar.AlwaysOn

    hoverEnabled: true
    padding: 2
    implicitWidth: thickness + 2 * padding
    implicitHeight: thickness + 2 * padding
    visible: size < 1 && policy !== T.ScrollBar.AlwaysOff
    // however long the list, the grip stays at least as long as the bar is wide
    minimumSize: orientation === Qt.Vertical ? width / Math.max(1, height) : height / Math.max(1, width)

    contentItem: Rectangle {
        implicitWidth: bar.thickness
        implicitHeight: bar.thickness
        radius: bar.thickness / 2
        color: Qt.alpha(bar.tint, bar.strength)
        opacity: bar.awake ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(160) } }
    }
}
