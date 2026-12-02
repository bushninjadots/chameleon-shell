pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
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
    readonly property string title: Qt.formatDate(new Date(), "dddd d MMMM").toUpperCase()
    readonly property string meta: TimeService.pillText
    readonly property color metaColor: Theme.nominal
    signal changed()

    function resetTab() {
        root.tab = TimeService.timers.length > 0 ? "timer" : TimeService.swRunning ? "stopwatch" : "calendar"
    }

    onActiveChanged: if (active) resetTab()
    Component.onCompleted: resetTab()
    spacing: 7

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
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
        Layout.fillWidth: true
        active: root.active || root.visible
        sourceComponent: root.tab === "stopwatch" ? swComp : root.tab === "timer" ? timerComp : calComp
    }
    Component { id: calComp; TimeCalendar {} }
    Component { id: swComp; TimeStopwatch {} }
    Component { id: timerComp; TimeTimers {} }
}
