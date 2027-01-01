import QtQuick
import qs.services
import qs.components

// LauncherModeChips — APPS / CLIP mode chips, extracted from LauncherWindow (ceiling trim).
Row {
    id: modes
    required property var host
    spacing: 4

    Repeater {
        model: [ { m: "apps", t: "APPS" }, { m: "clip", t: "CLIP" } ]
        Rectangle {
            radius: Theme.corner(5)
            id: chip
            required property var modelData
            readonly property bool active: Ui.launcherMode === chip.modelData.m
            width: 38
            height: 26
            color: chip.active ? Theme.signal : (mcMouse.containsMouse ? Theme.surface : Theme.base)
            border.width: 1
            border.color: chip.active ? Theme.signal : Theme.outline

            LauncherLabel {
                anchors.centerIn: parent
                text: chip.modelData.t
                color: chip.active ? Theme.base : Theme.textSecondary
                font.pixelSize: Theme.sizeRead
            }

            PanelAction {
                label: qsTr("Switch launcher mode")
                id: mcMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onActivated: modes.host.launcher.switchMode(chip.modelData.m)
            }
        }
    }
}
