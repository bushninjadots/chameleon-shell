import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.island

// Tabular clock inside BarWell (clockStyle "glitch": the multi-mode GlitchClock; right click cycles time / uptime / hex). Click opens the Time popup (modules/island/TimePopup: calendar + notes, stopwatch,
// timers); while a timer or the stopwatch runs the pill shows it beside the time. Chevron becomes a signal bar while open.
Module {
    id: root
    readonly property bool playing: Mpris.players.values.some(p => p.isPlaying)
    readonly property bool balanced: bar !== null && section === "center" && density !== "icon"
        && (bar.cfg.center || []).every(k => k === "clock" || (k === "visualizer" && !playing && !Ui.editMode))
    readonly property string format: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool open: popupHost.open
    readonly property var activity: activitySrc.current          // IslandActivity: recording, charger, Song ID, timers
    readonly property date now: clock.date
    // the large time over the date (HubFace): in a corner piece, or in the middle of a bar with room for it (clockStyle "large")
    bigFace: root.face !== "" ? root.face : !root.vertical && (ShellState.resolve(barId, moduleKey, "clockStyle") || "") === "large" && root.tall >= 38 ? "bar" : ""
    readonly property bool glitch: root.bigFace === "" && (ShellState.resolve(barId, moduleKey, "clockStyle") || "") === "glitch"
    readonly property string timeText: Qt.formatDateTime(ChronoService.zoned(clock.date), format)
    // the rail follows the 12 or 24 hour choice too (the AM/PM mark does not fit there)
    readonly property string hourText: /ap/i.test(format) ? Qt.formatDateTime(ChronoService.zoned(clock.date), "hh AP").slice(0, 2) : Qt.formatDateTime(ChronoService.zoned(clock.date), "HH")
    tip: bar && bar.popouts ? "" : Qt.formatDateTime(ChronoService.zoned(clock.date), "dddd d MMMM") + ", " + timeText + (activity ? " · " + activity.text : "")
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: timeText + (activity ? ", " + activity.text : "") + (open ? ", close calendar and timers" : ", open calendar and timers")
    Accessible.onPressAction: toggleDrawer()
    Keys.onSpacePressed: toggleDrawer()
    Keys.onReturnPressed: toggleDrawer()
    function toggleDrawer() { popupHost.toggle() }
    IslandPopupHost { id: popupHost; module: root; pageKey: "time"; popup: Qt.resolvedUrl("../island/TimePopup.qml") }

    IslandActivitySource { id: activitySrc; bar: root.bar; active: root.bar !== null && root.density !== "icon" }
    SystemClock { id: clock; precision: root.format.indexOf("s") >= 0 ? SystemClock.Seconds : SystemClock.Minutes }
    BarWell {
        id: well
        mod: root
        padX: 9
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Loader {
            active: root.bigFace !== ""; visible: active
            sourceComponent: HubFace { kind: "clock"; face: root.bigFace; root: well.mod }
        }
        Row {
            visible: !root.vertical && root.bigFace === ""
            spacing: 6
            Item { visible: root.balanced; width: chevWrap.width; height: 1 }
            GlitchClock {
                id: glitchRef
                visible: root.glitch
                anchors.verticalCenter: parent.verticalCenter
                live: root.glitch && root.visible
                motion: !Theme.reducedMotion
                pixelSize: Theme.sizeLg
                compact: root.density !== "full"
                twelveHour: /ap/i.test(root.format)
            }
            RollingLabel {
                visible: !root.glitch
                text: root.timeText
                strong: true
                pixelSize: Theme.sizeLg
                anchors.verticalCenter: parent.verticalCenter
            }
            Row {
                visible: root.activity !== null
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    visible: root.activity !== null && root.activity.tone === "live"
                    width: 6; height: 6; radius: 3
                    color: Theme.signal
                    anchors.verticalCenter: parent.verticalCenter
                }
                BarLabel {
                    text: root.activity ? root.word(root.activity.text, root.activity.text.toUpperCase().replace("RECORDING", "REC")) : ""
                    baseColor: !root.activity ? Theme.textSecondary : root.activity.tone === "nominal" ? Theme.nominal
                             : root.activity.tone === "live" ? Theme.text : Theme.textSecondary
                    font.pixelSize: Theme.sizeSm
                    anchors.verticalCenter: parent.verticalCenter
                }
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
            visible: root.vertical && root.bigFace === ""
            spacing: 1
            BarLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.hourText
                strong: true; font.pixelSize: Theme.sizeMd
            }
            BarLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(ChronoService.zoned(clock.date), "mm")
                strong: true; baseColor: Theme.textSecondary; font.pixelSize: Theme.sizeSm
            }
        }
    }
    MouseArea {
        id: mouse; anchors { fill: parent; topMargin: -well.over; bottomMargin: -well.over } hoverEnabled: true; enabled: !Ui.editMode; cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => { if (m.button === Qt.RightButton && root.glitch) glitchRef.cycle(); else root.toggleDrawer() }
    }
}
