import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.services

// Tabular clock, "02:47 AM" by default. The chevron opens the media/telemetry drawer and turns into a vermilion "-".
// Format and timezone come from layout.clockFormat / layout.clockTimezone (SYS.CFG → BAR → CLOCK, or IPC).
Module {
    id: root
    // Optical centring: when the clock is the only visible module of the centre section, a leading spacer
    // as wide as the chevron keeps the digits on the screen's centre line instead of 7px left of it.
    readonly property string section: moduleKey.split(".")[1] || ""
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool balanced: bar !== null && section === "center" && density !== "icon"
        && (bar.cfg.center || []).every(k => k === "clock" || (k === "visualizer" && !playing && !Ui.editMode))
    readonly property string format: ShellState.layout.clockFormat || "hh:mm AP"
    implicitWidth: row.implicitWidth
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
    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Item { visible: root.balanced; width: chev.implicitWidth; height: 1 }
        RollingLabel {   // changed digits roll on the minute (inspiration R2)
            text: root.timeText
            strong: true
            pixelSize: Theme.sizeLg
        }
        BarLabel {
            id: chev
            visible: root.density !== "icon"
            text: root.open ? "-" : "⌄"
            baseColor: root.open || root.activeFocus ? root.accentColor : Theme.muted
            font.pixelSize: Theme.sizeSm
        }
    }
    MouseArea { anchors.fill: parent; enabled: !Ui.editMode; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleDrawer() }
}
