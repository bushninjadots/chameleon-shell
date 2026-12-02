pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.bento

// TimePopup — the clock island's popup: CALENDAR (notes + reminders) · STOPWATCH · TIMER. Opens on the tab that is
// running (timer, then stopwatch), else the calendar.
IslandPopup {
    id: pop
    property string tab: "calendar"     // picked once on open (below); after that only the tab buttons change it
    title: Qt.formatDate(new Date(), "dddd d MMMM").toUpperCase()
    meta: TimeService.pillText
    metaColor: Theme.nominal
    panelW: 340
    Component.onCompleted: pop.tab = TimeService.timers.length > 0 ? "timer" : TimeService.swRunning ? "stopwatch" : "calendar"

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: [{ k: "calendar", t: qsTr("CALENDAR") }, { k: "stopwatch", t: qsTr("STOPWATCH") }, { k: "timer", t: qsTr("TIMER") }]
            IslandButton {
                required property var modelData
                text: modelData.t
                selected: pop.tab === modelData.k
                Layout.fillWidth: true
                onActivated: pop.tab = modelData.k
            }
        }
    }
    Loader {
        Layout.fillWidth: true
        sourceComponent: pop.tab === "stopwatch" ? swComp : pop.tab === "timer" ? timerComp : calComp
    }
    Component { id: calComp; TimeCalendar {} }
    Component { id: swComp; TimeStopwatch {} }
    Component { id: timerComp; TimeTimers {} }
}
