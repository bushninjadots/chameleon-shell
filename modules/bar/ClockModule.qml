import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.island

// Tabular clock inside BarWell. Click opens the Time popup (modules/island/TimePopup: calendar + notes, stopwatch,
// timers); while a timer or the stopwatch runs the pill shows it beside the time. Chevron becomes a signal bar while open.
Module {
    id: root
    readonly property string section: moduleKey.split(".")[1] || ""
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool balanced: bar !== null && section === "center" && density !== "icon"
        && (bar.cfg.center || []).every(k => k === "clock" || (k === "visualizer" && !playing && !Ui.editMode))
    readonly property string format: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool open: popupHost.open
    readonly property string timeText: Qt.formatDateTime(ChronoService.zoned(clock.date), format)
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: timeText + (TimeService.pillText ? ", " + TimeService.pillText : "") + (open ? ", close calendar and timers" : ", open calendar and timers")
    Accessible.onPressAction: toggleDrawer()
    Keys.onSpacePressed: toggleDrawer()
    Keys.onReturnPressed: toggleDrawer()
    function toggleDrawer() { popupHost.toggle() }
    IslandPopupHost { id: popupHost; module: root; pageKey: "time"; popup: Qt.resolvedUrl("../island/TimePopup.qml") }
    Component.onCompleted: Qt.callLater(() => { if (root.bar && root.bar.drawerOpener !== undefined && !root.bar.drawerOpener) root.bar.drawerOpener = root })   // IPC drawer() still grows out of the clock

    SystemClock { id: clock; precision: root.format.indexOf("s") >= 0 ? SystemClock.Seconds : SystemClock.Minutes }
    BarWell {
        id: well
        mod: root
        padX: 9
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Row {
            visible: !root.vertical
            spacing: 7
            Item { visible: root.balanced; width: chevWrap.width; height: 1 }
            RollingLabel {
                text: root.timeText
                strong: true
                pixelSize: Theme.sizeLg
                anchors.verticalCenter: parent.verticalCenter
            }
            BarLabel {
                visible: TimeService.pillText !== "" && root.density !== "icon"
                text: TimeService.pillText
                baseColor: Theme.nominal
                font.pixelSize: Theme.sizeSm
                anchors.verticalCenter: parent.verticalCenter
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
        Column {
            visible: root.vertical
            spacing: 1
            BarLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(ChronoService.zoned(clock.date), "HH")
                strong: true; font.pixelSize: Theme.sizeMd
            }
            BarLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(ChronoService.zoned(clock.date), "mm")
                strong: true; baseColor: Theme.textSecondary; font.pixelSize: Theme.sizeSm
            }
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; enabled: !Ui.editMode; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleDrawer() }
}
