pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.bento

// TimeBody — shared body for Clock popout (BarPopoutStage & standalone TimePopup).
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 340
    property string tab: "calendar"
    readonly property string todayKey: TimeService.dayKey(clock.date)
    readonly property string title: Qt.formatDate(new Date(todayKey + "T12:00:00"), "dddd d MMMM").toUpperCase()
    readonly property string meta: TimeService.pillText
    readonly property color metaColor: Theme.nominal
    signal changed()
    spacing: 7

    onActiveChanged: if (active) resetTab()
    Component.onCompleted: resetTab()

    RowLayout {
        spacing: Theme.spaceXs
        Layout.fillWidth: true
        Repeater {
            model: [{ k: "calendar", t: qsTr("CALENDAR") }, { k: "stopwatch", t: qsTr("STOPWATCH") }, { k: "timer", t: qsTr("TIMER") }]
            IslandButton {
                required property var modelData
                text: modelData.t
                selected: root.tab === modelData.k
                Layout.fillWidth: true
                onActivated: root.tab = modelData.k
            }
        }
    }

    Loader {
        active: root.active || root.visible
        sourceComponent: root.tab === "stopwatch" ? swComp : root.tab === "timer" ? timerComp : calComp
        Layout.fillWidth: true
    }
    Component { id: calComp; TimeCalendar { today: new Date(root.todayKey + "T12:00:00") } }
    Component { id: swComp; TimeStopwatch {} }
    Component { id: timerComp; TimeTimers {} }

    SystemClock {
        id: clock
        enabled: root.active
        precision: SystemClock.Minutes
    }

    function resetTab() {
        root.tab = TimeService.timers.length > 0 ? "timer" : TimeService.swRunning ? "stopwatch" : "calendar"
    }
}
