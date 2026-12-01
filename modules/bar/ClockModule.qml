import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.services
import qs.components

// Tabular clock inside BarWell. Chevron toggles the media/telemetry drawer and becomes a signal bar while open.
Module {
    id: root
    readonly property string section: moduleKey.split(".")[1] || ""
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool balanced: bar !== null && section === "center" && density !== "icon"
        && (bar.cfg.center || []).every(k => k === "clock" || (k === "visualizer" && !playing && !Ui.editMode))
    readonly property string format: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool open: bar ? bar.drawerOpen : false
    readonly property string timeText: Qt.formatDateTime(ChronoService.zoned(clock.date), format)
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: timeText + (open ? ", close media panel" : ", open media panel")
    Accessible.onPressAction: toggleDrawer()
    Keys.onSpacePressed: toggleDrawer()
    Keys.onReturnPressed: toggleDrawer()
    function toggleDrawer() {
        if (!bar || Ui.editMode) return
        if (bar.drawerOpener !== undefined) bar.drawerOpener = root   // the drawer grows out of this island
        bar.drawerOpen = !bar.drawerOpen
    }
    Component.onCompleted: Qt.callLater(() => { if (typeof root.toggleDrawer === "function" && root.bar && root.bar.drawerOpener !== undefined && !root.bar.drawerOpener) root.bar.drawerOpener = root })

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
