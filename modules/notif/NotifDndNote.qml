import QtQuick
import qs.services
import qs.components

// NotifDndNote — the line in the history that says do not disturb is on.
Rectangle {
    visible: NotificationService.dnd
    implicitHeight: 24
    radius: Theme.corner(6)
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
    border.width: 1
    border.color: Theme.outline

    HazardBar {
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 32; height: 6
        variant: "signal"
        intensity: 0.7
    }

    NotifLabel {
        x: 46
        anchors.verticalCenter: parent.verticalCenter
        text: qsTr("Do not disturb is on. Only urgent alerts pop up.")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
    }
}
