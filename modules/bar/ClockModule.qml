import QtQuick
import Quickshell
import qs.services

// Tabular clock "02:47 AM". The chevron opens the media/telemetry drawer and turns into a vermilion "-".
Module {
    id: root
    implicitWidth: row.implicitWidth
    readonly property bool open: bar ? bar.drawerOpen : false
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 40
        BarLabel {
            text: Qt.formatDateTime(clock.date, "hh:mm AP")
            strong: true
            font.pixelSize: root.density === "full" ? Theme.sizeLg : Theme.sizeLg
        }
        BarLabel {
            visible: root.density !== "icon"
            text: root.open ? "-" : "⌄"
            color: root.open ? Theme.signal : Theme.muted
            font.pixelSize: Theme.sizeLg
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.bar) root.bar.drawerOpen = !root.bar.drawerOpen }
}
