pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// MarginWeek — the Notes Margin's week (NotesDayRibbon's small cousin): 7 days from today, an ink dot under days that
// hold a dated item in either store (NotesService.days), today in a neutral frame, the picked day underlined in signal
// (signal only marks that selection). A click says dayClicked(day); NotesMargin toggles its picked day.
Item {
    id: root
    required property string today            // "yyyy-MM-dd", refreshed by NotesMargin at midnight
    property string selected: ""              // the picked day ("" = none: the list shows today)
    readonly property var keys: N.weekDays(today)
    readonly property var weekdays: [qsTr("S"), qsTr("M"), qsTr("T"), qsTr("W"), qsTr("T"), qsTr("F"), qsTr("S")]
    signal dayClicked(string day)

    Accessible.role: Accessible.List
    Accessible.name: qsTr("This week")

    RowLayout {
        anchors.fill: parent
        spacing: 2

        Repeater {
            model: root.keys
            Item {
                id: cell
                required property string modelData
                readonly property var date: new Date(modelData + "T12:00:00")
                readonly property bool isToday: modelData === root.today
                readonly property bool isSel: modelData === root.selected
                readonly property bool marked: NotesService.days[modelData] === true
                Layout.fillWidth: true
                Layout.fillHeight: true
                Accessible.role: Accessible.Button
                Accessible.name: N.dayLabel(modelData) + (isToday ? ", " + qsTr("today") : "") + (marked ? ", " + qsTr("has notes") : "")
                Accessible.selected: isSel
                Accessible.onPressAction: root.dayClicked(cell.modelData)

                Rectangle {   // today: a neutral frame (signal is kept for the picked day)
                    visible: cell.isToday
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 4, 34)
                    height: parent.height - 4
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.hairline
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    LauncherLabel { anchors.horizontalCenter: parent.horizontalCenter; text: root.weekdays[cell.date.getDay()]; color: Theme.hudMuted; font.pixelSize: Theme.sizeXs }
                    LauncherLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(cell.date.getDate()).padStart(2, "0")
                        color: cell.isSel || cell.isToday || dayMa.containsMouse ? Theme.text : Theme.hudMuted
                        font.pixelSize: Theme.sizeMd
                        font.weight: cell.isSel || cell.isToday ? Font.DemiBold : Font.Normal
                    }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 4; height: 4; radius: 2; color: Theme.text; opacity: cell.marked ? 1 : 0 }
                }
                Rectangle { visible: cell.isSel; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } width: 18; height: 1.5; color: Theme.signal }
                MouseArea { id: dayMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.dayClicked(cell.modelData) }
            }
        }
    }
}
