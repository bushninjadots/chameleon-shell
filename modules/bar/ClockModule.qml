import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.services
import qs.components

// Tabular clock, "02:47 AM" by default. The chevron opens the media/telemetry drawer and turns into a signal bar.
// Format and timezone come from layout.clockFormat / layout.clockTimezone (SYS.CFG → BAR → CLOCK, or IPC).
Module {
    id: root
    // Optical centring: when the clock is the only visible module of the centre section, a leading spacer
    // as wide as the chevron keeps the digits on the screen's centre line instead of left of it.
    readonly property string section: moduleKey.split(".")[1] || ""
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool balanced: bar !== null && section === "center" && density !== "icon"
        && (bar.cfg.center || []).every(k => k === "clock" || (k === "visualizer" && !playing && !Ui.editMode))
    readonly property string format: ShellState.layout.clockFormat || "hh:mm AP"
    implicitWidth: well.implicitWidth
    implicitHeight: 24
    readonly property bool open: bar ? bar.drawerOpen : false
    readonly property string timeText: Qt.formatDateTime(ChronoService.zoned(clock.date), format)
    activeFocusOnTab: bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: timeText + (open ? ", close media panel" : ", open media panel")
    Accessible.onPressAction: toggleDrawer()
    Keys.onSpacePressed: toggleDrawer()
    Keys.onReturnPressed: toggleDrawer()
    function toggleDrawer() { if (bar && !Ui.editMode) bar.drawerOpen = !bar.drawerOpen }
    // seconds precision only when the format shows seconds
    SystemClock { id: clock; precision: root.format.indexOf("s") >= 0 ? SystemClock.Seconds : SystemClock.Minutes }
    Rectangle {
        id: well
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: row.implicitWidth + 18
        height: 24
        radius: root.wellRadius
        color: root.open || mouse.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: root.open || root.activeFocus ? Theme.signal : Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 7
            Item { visible: root.balanced; width: chevWrap.width; height: 1 }
            RollingLabel {   // changed digits roll on the minute (inspiration R2)
                text: root.timeText
                strong: true
                pixelSize: Theme.sizeLg
            }
            Item {
                id: chevWrap
                visible: root.density !== "icon"
                width: 10; height: 10
                anchors.verticalCenter: parent.verticalCenter
                LineIcon {
                    visible: !root.open
                    anchors.centerIn: parent
                    name: "chevron"
                    width: 10; height: 10
                    color: root.activeFocus ? root.accentColor : Theme.textSecondary
                }
                Rectangle {
                    visible: root.open
                    anchors.centerIn: parent
                    width: 8; height: 2; radius: 1
                    color: root.accentColor
                }
            }
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; enabled: !Ui.editMode; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleDrawer() }
}
