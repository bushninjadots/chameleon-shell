pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// NotesDayRibbon — the stage's bottom strip: 14 days from today - 3 (‹ › move a week), a dot under days that hold a dated
// item in either store (NotesService.days), today in a neutral frame, the selected day (Ui.noteDay, else today)
// underlined in signal. A click sets Ui.noteDay (shared with Bento) and says so (picked: the stage shows the Days tab).
Item {
    id: root
    required property string today            // "yyyy-MM-dd", refreshed by the stage at midnight
    property int offset: 0                    // days, steps of 7
    readonly property string selected: Ui.noteDay || today
    readonly property var keys: N.ribbonDays(today, offset)
    readonly property var weekdays: [qsTr("S"), qsTr("M"), qsTr("T"), qsTr("W"), qsTr("T"), qsTr("F"), qsTr("S")]
    signal picked(string day)

    function pick(day) { Ui.noteDay = day; picked(day) }

    Accessible.role: Accessible.List
    Accessible.name: qsTr("Days")

    RowLayout {
        anchors.fill: parent
        spacing: 4

        LauncherLabel {
            text: "‹"
            Layout.preferredWidth: 28
            Layout.fillHeight: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: prevMa.containsMouse ? Theme.text : Theme.textSecondary
            font.pixelSize: Theme.sizeLg
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Earlier week")
            Accessible.onPressAction: root.offset += -7
            MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.offset += -7 }
        }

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
                Accessible.onPressAction: root.pick(cell.modelData)

                Rectangle {   // today: a neutral frame (signal is kept for the selection)
                    visible: cell.isToday
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 4, 34)
                    height: parent.height - 4
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.hairline
                    radius: 2
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    LauncherLabel { anchors.horizontalCenter: parent.horizontalCenter; text: root.weekdays[cell.date.getDay()]; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    LauncherLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(cell.date.getDate()).padStart(2, "0")
                        color: cell.isSel || cell.isToday || dayMa.containsMouse ? Theme.text : Theme.textSecondary
                        font.pixelSize: Theme.sizeRead
                        font.weight: cell.isSel || cell.isToday ? Font.DemiBold : Font.Normal
                    }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 4; height: 4; radius: 2; color: Theme.text; opacity: cell.marked ? 1 : 0 }
                }
                Rectangle { visible: cell.isSel; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } width: 18; height: 1.5; color: Theme.signal }
                MouseArea { id: dayMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pick(cell.modelData) }
            }
        }

        LauncherLabel {
            text: "›"
            Layout.preferredWidth: 28
            Layout.fillHeight: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: nextMa.containsMouse ? Theme.text : Theme.textSecondary
            font.pixelSize: Theme.sizeLg
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Later week")
            Accessible.onPressAction: root.offset += 7
            MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.offset += 7 }
        }
    }
}