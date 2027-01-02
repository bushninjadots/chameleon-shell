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
    id: root
    required property date today
    property int year: today.getFullYear()
    property int month: today.getMonth()
    property string selected: TimeService.dayKey(today)
    readonly property var cells: Cal.monthGrid(root.year, root.month, root.today)
    readonly property var dayNotes: TimeService.notesFor(root.selected)
    property string fault: ""
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        BentoLabel { text: Qt.formatDate(new Date(root.year, root.month, 1), "MMMM yyyy"); font.pixelSize: Theme.sizeMd; Layout.fillWidth: true }
        IslandButton { text: "‹"; label: qsTr("Previous month"); onActivated: root.shift(-1) }
        IslandButton { text: qsTr("Today"); label: qsTr("This month"); onActivated: { root.year = root.today.getFullYear(); root.month = root.today.getMonth(); root.selected = TimeService.dayKey(root.today) } }
        IslandButton { text: "›"; label: qsTr("Next month"); onActivated: root.shift(1) }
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
                font.pixelSize: Theme.sizeRead
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
            }
        }
        Repeater {
            model: root.cells
            Rectangle {
                id: cell
                required property var modelData
                readonly property string key: TimeService.dayKey(modelData.date)
                readonly property bool isSel: key === root.selected
                implicitHeight: 24
                radius: Theme.corner(6)
                color: cell.isSel ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18) : act.containsMouse ? Theme.surface : "transparent"
                border.width: cell.modelData.isToday || act.activeFocus ? 1 : 0
                border.color: act.activeFocus ? Theme.signal : Theme.text      // today: a neutral frame, signal = focus / selection
                Layout.fillWidth: true
                BentoLabel {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -2
                    text: cell.modelData.day
                    font.pixelSize: Theme.sizeRead
                    color: cell.isSel ? Theme.signalInk : cell.modelData.inMonth ? Theme.text : Theme.muted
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
                        root.selected = cell.key
                        root.fault = ""   // an old fault belongs to the day it was made on
                        if (!cell.modelData.inMonth) { root.year = cell.modelData.date.getFullYear(); root.month = cell.modelData.date.getMonth() }
                    }
                }
            }
        }
    }

    Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true }
    BentoLabel {
        text: root.selected === TimeService.dayKey(root.today)
              ? qsTr("Notes")
              : Qt.formatDate(new Date(root.selected + "T12:00:00"), "dddd d MMMM")
        font.pixelSize: Theme.sizeRead
        Layout.fillWidth: true
    }
    Repeater {
        model: root.dayNotes
        RowLayout {
            id: noteRow
            required property var modelData
            spacing: 6
            Layout.fillWidth: true
            BentoLabel {
                visible: noteRow.modelData.remindAt > 0
                text: Qt.formatTime(new Date(noteRow.modelData.remindAt), "HH:mm")
                color: noteRow.modelData.fired ? Theme.textSecondary : Theme.nominal
                font.pixelSize: Theme.sizeRead
            }
            BentoLabel {
                text: noteRow.modelData.text
                font.pixelSize: Theme.sizeRead
                font.weight: Font.Medium
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                Layout.fillWidth: true
            }
            IslandButton { text: "×"; label: qsTr("Delete note"); onActivated: TimeService.removeNote(noteRow.modelData.id) }
        }
    }
    BentoLabel {
        visible: root.dayNotes.length === 0
        text: qsTr("No notes for this day")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
    }
    RowLayout {
        spacing: 4
        Layout.fillWidth: true
        IslandField { id: noteField; placeholder: qsTr("Add a note"); maximumLength: 200; Layout.fillWidth: true; onAccepted: root.add() }
        IslandField { id: timeField; placeholder: qsTr("HH:MM"); maximumLength: 5; Layout.preferredWidth: 58; onAccepted: root.add() }
        IslandButton { text: "+"; label: qsTr("Add note"); onActivated: root.add() }
    }
    BentoLabel { visible: root.fault.length > 0; text: root.fault; color: Theme.warning; font.pixelSize: Theme.sizeRead }

    function shift(delta) {
        const d = new Date(root.year, root.month + delta, 1)
        root.year = d.getFullYear()
        root.month = d.getMonth()
    }
    function add() {
        if (!noteField.text.trim()) { if (timeField.text.trim()) root.fault = "[!] " + qsTr("Type the note first, then its time"); return }
        if (TimeService.addNote(root.selected, noteField.text, timeField.text.trim())) {
            noteField.clear(); timeField.clear(); root.fault = ""
        } else root.fault = "[!] " + qsTr("Reminder time must look like 14:30")
    }
}
