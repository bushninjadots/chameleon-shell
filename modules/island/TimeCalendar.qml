pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../bento/ControlCenterLayout.js" as Cal

// TimeCalendar — month grid (today marked, a dot under days with notes); pick a day to see / add its notes, each with
// an optional reminder time that fires a notification (TimeService).
ColumnLayout {
    id: cal
    property date today: new Date()
    property int year: today.getFullYear()
    property int month: today.getMonth()
    property string selected: TimeService.dayKey(today)
    readonly property var cells: Cal.monthGrid(cal.year, cal.month, cal.today)
    readonly property var dayNotes: TimeService.notesFor(cal.selected)
    readonly property var monthNames: [qsTr("JAN"), qsTr("FEB"), qsTr("MAR"), qsTr("APR"), qsTr("MAY"), qsTr("JUN"), qsTr("JUL"), qsTr("AUG"), qsTr("SEP"), qsTr("OCT"), qsTr("NOV"), qsTr("DEC")]
    property string fault: ""
    spacing: 6

    function shift(delta) {
        const d = new Date(cal.year, cal.month + delta, 1)
        cal.year = d.getFullYear()
        cal.month = d.getMonth()
    }
    function add() {
        if (!noteField.text.trim()) return
        if (TimeService.addNote(cal.selected, noteField.text, timeField.text.trim())) {
            noteField.clear(); timeField.clear(); cal.fault = ""
        } else cal.fault = "[!] " + qsTr("Reminder time must look like 14:30")
    }

    RowLayout {
        Layout.fillWidth: true
        BentoLabel { text: cal.monthNames[cal.month] + " " + cal.year; font.pixelSize: Theme.sizeMd; Layout.fillWidth: true }
        IslandButton { text: "‹"; label: qsTr("Previous month"); onActivated: cal.shift(-1) }
        IslandButton { text: qsTr("TODAY"); label: qsTr("This month"); onActivated: { cal.year = cal.today.getFullYear(); cal.month = cal.today.getMonth(); cal.selected = TimeService.dayKey(cal.today) } }
        IslandButton { text: "›"; label: qsTr("Next month"); onActivated: cal.shift(1) }
    }

    GridLayout {
        columns: 7
        rowSpacing: 1
        columnSpacing: 1
        Layout.fillWidth: true
        Repeater {
            model: [qsTr("M"), qsTr("T"), qsTr("W"), qsTr("T"), qsTr("F"), qsTr("S"), qsTr("S")]
            BentoLabel {
                required property string modelData
                text: modelData
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeXs
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
            }
        }
        Repeater {
            model: cal.cells
            Rectangle {
                id: cell
                required property var modelData
                readonly property string key: TimeService.dayKey(modelData.date)
                readonly property bool isSel: key === cal.selected
                Layout.fillWidth: true
                implicitHeight: 24
                radius: 2
                color: cell.isSel ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18) : act.containsMouse ? Theme.surface : "transparent"
                border.width: cell.modelData.isToday || act.activeFocus ? 1 : 0
                border.color: act.activeFocus ? Theme.signal : Theme.text      // today: a neutral frame, signal = focus / selection
                BentoLabel {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -2
                    text: cell.modelData.day
                    font.pixelSize: Theme.sizeSm
                    color: cell.isSel ? Theme.signal : cell.modelData.inMonth ? Theme.text : Theme.muted
                }
                Rectangle {
                    visible: TimeService.noteDays[cell.key] === true
                    width: 4; height: 4; radius: 2
                    color: cell.isSel ? Theme.signal : Theme.text
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
                }
                PanelAction {
                    id: act
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    label: Qt.formatDate(cell.modelData.date, "d MMMM yyyy") + (TimeService.noteDays[cell.key] ? ", " + qsTr("has notes") : "")
                    onActivated: {
                        cal.selected = cell.key
                        if (!cell.modelData.inMonth) { cal.year = cell.modelData.date.getFullYear(); cal.month = cell.modelData.date.getMonth() }
                    }
                }
            }
        }
    }

    Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true }
    BentoLabel {
        text: Qt.formatDate(new Date(cal.selected + "T12:00:00"), "dddd d MMMM").toUpperCase()
        font.pixelSize: Theme.sizeSm
        Layout.fillWidth: true
    }
    Repeater {
        model: cal.dayNotes
        RowLayout {
            id: noteRow
            required property var modelData
            Layout.fillWidth: true
            spacing: 6
            BentoLabel {
                visible: noteRow.modelData.remindAt > 0
                text: Qt.formatTime(new Date(noteRow.modelData.remindAt), "HH:mm")
                color: noteRow.modelData.fired ? Theme.textSecondary : Theme.nominal
                font.pixelSize: Theme.sizeSm
            }
            BentoLabel {
                text: noteRow.modelData.text
                font.pixelSize: Theme.sizeSm
                font.weight: Font.Medium
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                Layout.fillWidth: true
            }
            IslandButton { text: "×"; label: qsTr("Delete note"); implicitHeight: 18; onActivated: TimeService.removeNote(noteRow.modelData.id) }
        }
    }
    BentoLabel {
        visible: cal.dayNotes.length === 0
        text: qsTr("No notes for this day")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeXs
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        IslandField { id: noteField; placeholder: qsTr("Add a note"); maximumLength: 200; Layout.fillWidth: true; onAccepted: cal.add() }
        IslandField { id: timeField; placeholder: qsTr("HH:MM"); maximumLength: 5; Layout.preferredWidth: 58; onAccepted: cal.add() }
        IslandButton { text: "+"; label: qsTr("Add note"); onActivated: cal.add() }
    }
    BentoLabel { visible: cal.fault.length > 0; text: cal.fault; color: Theme.warning; font.pixelSize: Theme.sizeXs }
}
