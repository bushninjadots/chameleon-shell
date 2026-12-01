pragma ComponentBehavior: Bound
import QtQuick
import qs.services

Item {
    id: detail
    required property var bar
    readonly property string style: bar.cfg.conceptStyle || ""
    // the "telemetry" readout row (SYS.STATUS / NET) was removed with the bar's telemetry modules (2026-12-01)
    visible: !bar.isBottom && bar.shape === "notch" && (style === "clean" || style === "telemetry")

    Rectangle {
        visible: detail.style === "clean" && (detail.bar.cfg.left || []).length === 0
        x: 14; y: Math.round((detail.bar.barH - height) / 2)
        width: 14; height: 2; radius: 1
        color: launchHover.hovered ? Theme.signal : Theme.textSecondary
        Item {
            anchors.centerIn: parent; width: 32; height: detail.bar.barH
            Accessible.role: Accessible.Button
            Accessible.name: "Open launcher"
            Accessible.onPressAction: if (!Ui.editMode) Ui.launcherOpen = !Ui.launcherOpen
            HoverHandler { id: launchHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: !Ui.editMode; onTapped: Ui.launcherOpen = !Ui.launcherOpen }
        }
    }
}
