import QtQuick
import qs.services
import "../inkwell"
import "../../services/notes/NotesPhrase.js" as P

// NotesDays — a week of days, a dot under each that holds something; the arrows turn a week on or back.
Item {
    id: days
    required property var book
    signal picked(string day)
    height: 62
    readonly property real cell: (width - 60) / 7
    InkwellButton { id: back; x: -6; size: 34; anchors.verticalCenter: parent.verticalCenter; icon: "chevron"; turn: 90; label: qsTr("A week back"); onPicked: days.book.week -= 7 }
    InkwellButton { x: parent.width - width + 6; size: 34; anchors.verticalCenter: parent.verticalCenter; icon: "chevron"; turn: -90; label: qsTr("A week on"); onPicked: days.book.week += 7 }
    Repeater {
        model: days.book.week7
        Item {
            id: cell
            required property string modelData
            required property int index
            readonly property bool on: days.book.day === cell.modelData
            readonly property var date: P.dateOf(cell.modelData)
            x: 30 + cell.index * days.cell
            width: days.cell; height: days.height
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: P.dayName(cell.modelData, days.book.now, true)
            Accessible.onPressAction: days.picked(cell.modelData)
            Keys.onSpacePressed: days.picked(cell.modelData)
            Keys.onReturnPressed: days.picked(cell.modelData)
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 4
                NotesText { anchors.horizontalCenter: parent.horizontalCenter; role: "sub"; text: Qt.formatDate(cell.date, "ddd") }
                NotesText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    role: "head"
                    font.pixelSize: Math.round(Theme.sizeXl * 1.15)
                    text: cell.date.getDate()
                    color: cell.on || cell.activeFocus ? Theme.signal : Theme.text
                }
            }
            Rectangle { visible: !!NotesService.days[cell.modelData]; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 7; width: 5; height: 5; radius: width / 2; color: cell.on ? Theme.signal : Theme.textSecondary }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: days.picked(cell.modelData) }
        }
    }
}
