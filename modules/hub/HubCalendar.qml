pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../bento/ControlCenterLayout.js" as LayoutMath

// HubCalendar — month calendar with notes pinned to dates (sandbox .hub-calendar). Monday-first grid from the
// bento calendar's LayoutMath.monthGrid; a dot marks days that hold a note. The notes are the shell's existing
// calendar notes + reminders (TimeService.notes, the clock's Time popup store) — HubDayNotes edits the chosen day.
// Today = bold; the chosen day = signal ink, underlined (selection).
HubSection {
    id: cal
    required property var host

    faultline: cal.host.faultline
    title: qsTr("Calendar")

    readonly property string todayKey: TimeService.dayKey(cal.host.zonedNow)
    property date selected: new Date()
    readonly property string selectedKey: TimeService.dayKey(cal.selected)
    property int viewYear: cal.selected.getFullYear()
    property int viewMonth: cal.selected.getMonth()
    readonly property var cells: {
        const all = LayoutMath.monthGrid(cal.viewYear, cal.viewMonth, null)
        let n = all.length
        while (n > 7 && !all[n - 7].inMonth) n -= 7     // drop trailing weeks that belong to the next month
        return all.slice(0, n)
    }
    readonly property var noteDays: TimeService.noteDays

    function stepMonth(delta) {
        const d = new Date(cal.viewYear, cal.viewMonth + delta, 1)
        cal.viewYear = d.getFullYear()
        cal.viewMonth = d.getMonth()
    }
    function choose(d) {
        cal.selected = d
        cal.viewYear = d.getFullYear()
        cal.viewMonth = d.getMonth()
    }

    Connections {
        target: cal.host
        function onOpenChanged() { if (cal.host.open) cal.choose(ChronoService.zoned(new Date())) }
    }

    headerRight: HubButton {
        text: qsTr("Today")
        pixelSize: Theme.sizeMd
        label: qsTr("Jump to today")
        onClicked: cal.choose(ChronoService.zoned(new Date()))
    }

    Item {
        width: parent.width
        height: 30
        HubButton {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            icon: "left"; label: qsTr("Previous month")
            onClicked: cal.stepMonth(-1)
        }
        HubText {
            anchors.centerIn: parent
            text: new Date(cal.viewYear, cal.viewMonth, 1).toLocaleDateString(ChronoService.locale, "MMMM yyyy")
            font.pixelSize: Theme.sizeLg
            font.weight: Font.DemiBold
            Accessible.role: Accessible.Heading
        }
        HubButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            icon: "right"; label: qsTr("Next month")
            onClicked: cal.stepMonth(1)
        }
    }

    Grid {
        id: week
        width: parent.width
        columns: 7
        columnSpacing: 3
        Accessible.ignored: true
        Repeater {
            model: 7
            HubText {
                required property int index
                width: (week.width - week.columnSpacing * 6) / 7
                horizontalAlignment: Text.AlignHCenter
                text: ChronoService.locale.dayName((index + 1) % 7, Locale.ShortFormat)
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                lineHeight: 1.7
            }
        }
    }

    Grid {
        id: days
        width: parent.width
        columns: 7
        columnSpacing: 3
        Repeater {
            model: cal.cells
            Item {
                id: cell
                required property var modelData
                readonly property string key: TimeService.dayKey(cell.modelData.date)
                readonly property bool chosen: cell.key === cal.selectedKey
                readonly property bool today: cell.key === cal.todayKey
                width: (days.width - days.columnSpacing * 6) / 7
                height: 23
                HubText {
                    id: num
                    visible: cell.modelData.inMonth
                    anchors.centerIn: parent
                    text: String(cell.modelData.day)
                    color: cell.chosen ? Theme.signal : dayHit.containsMouse || dayHit.activeFocus ? Theme.text : cell.today ? Theme.text : Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeLg
                    font.weight: cell.chosen || cell.today ? Font.Bold : Font.Medium
                    font.underline: cell.chosen
                }
                Rectangle {
                    visible: cell.modelData.inMonth && cell.today && !cell.chosen
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: num.bottom
                    width: 10; height: 1
                    color: Theme.textSecondary
                }
                Rectangle {
                    visible: cell.modelData.inMonth && cal.noteDays[cell.key] === true
                    x: num.x + num.width + 1; y: 3
                    width: 4; height: 4; radius: 2
                    color: Theme.prismPrimary
                }
                PanelAction {
                    id: dayHit
                    anchors.fill: parent
                    visible: cell.modelData.inMonth
                    enabled: cell.modelData.inMonth
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    label: cell.modelData.date.toLocaleDateString(ChronoService.locale, "dddd, MMMM d")
                        + (cal.noteDays[cell.key] === true ? qsTr(", has notes") : "")
                    onActivated: cal.choose(cell.modelData.date)
                }
            }
        }
    }

    HubDayNotes {
        width: parent.width
        host: cal.host
        day: cal.selectedKey
        dayLabel: cal.selected.toLocaleDateString(ChronoService.locale, "dddd, MMMM d")
    }
}
