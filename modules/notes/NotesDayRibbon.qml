pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// NotesDayRibbon — the stage's bottom strip: 14 days from today - 3 (‹ › move a week), a dot under days that hold a dated
// item in either store (NotesService.days), today in a neutral frame, the selected day (Ui.noteDay, else today)
// underlined in signal. A click sets Ui.noteDay (shared with Bento) and says so (picked: the stage shows the Days tab).
FocusScope {
    id: root
    required property string today            // "yyyy-MM-dd", refreshed by the stage at midnight
    property int offset: 0                    // days, steps of 7
    property int focusIdx: -1
    readonly property string selected: Ui.noteDay || today
    readonly property var keys: N.ribbonDays(today, offset)
    readonly property var weekdays: [qsTr("S"), qsTr("M"), qsTr("T"), qsTr("W"), qsTr("T"), qsTr("F"), qsTr("S")]
    signal picked(string day)
    signal backRequested()

    activeFocusOnTab: true
    onActiveFocusChanged: if (activeFocus && focusIdx < 0) {
        const i = keys.indexOf(selected)
        focusIdx = i >= 0 ? i : 3
    }
    function enter() {
        const i = keys.indexOf(selected)
        focusIdx = i >= 0 ? i : 3
        forceActiveFocus()
    }
    function stepDay(delta) {
        const cur = focusIdx >= 0 ? focusIdx : 3
        const next = cur + delta
        if (next < 0) { offset -= 7; focusIdx = next + 7 }
        else if (next >= keys.length) { offset += 7; focusIdx = next - 7 }
        else focusIdx = next
    }
    function pick(day) { picked(day) }

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Left || e.key === Qt.Key_H) stepDay(-1)
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) stepDay(1)
        else if (e.key === Qt.Key_BracketLeft || e.key === Qt.Key_PageUp) offset -= 7
        else if (e.key === Qt.Key_BracketRight || e.key === Qt.Key_PageDown) offset += 7
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
            const d = keys[focusIdx >= 0 ? focusIdx : 3]
            if (d) pick(d)
        } else if (e.key === Qt.Key_Up || e.key === Qt.Key_Escape) backRequested()
        else return
        e.accepted = true
    }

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
                required property int index
                readonly property var date: new Date(modelData + "T12:00:00")
                readonly property bool isToday: modelData === root.today
                readonly property bool isSel: modelData === root.selected
                readonly property bool isKeyFocus: root.activeFocus && root.focusIdx === index
                readonly property bool marked: NotesService.days[modelData] === true
                Layout.fillWidth: true
                Layout.fillHeight: true
                Accessible.role: Accessible.Button
                Accessible.name: N.dayLabel(modelData) + (isToday ? ", " + qsTr("today") : "") + (marked ? ", " + qsTr("has notes") : "")
                Accessible.selected: isSel
                Accessible.onPressAction: root.pick(cell.modelData)

                Rectangle {   // Monolith rounded day pill: hover wash, signal wash on selection, hairline today
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 4, 38)
                    height: parent.height - 4
                    radius: Theme.corner(6)
                    color: cell.isSel ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                         : (dayMa.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55) : "transparent")
                    border.width: cell.isToday || cell.isKeyFocus ? 1 : 0
                    border.color: cell.isKeyFocus ? Theme.signal : Theme.hairline
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    LauncherLabel { anchors.horizontalCenter: parent.horizontalCenter; text: root.weekdays[cell.date.getDay()]; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    LauncherLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(cell.date.getDate()).padStart(2, "0")
                        color: cell.isSel || cell.isToday || cell.isKeyFocus || dayMa.containsMouse ? Theme.text : Theme.textSecondary
                        font.pixelSize: Theme.sizeRead
                        font.weight: cell.isSel || cell.isToday ? Font.DemiBold : Font.Normal
                    }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 4; height: 4; radius: 2; color: Theme.prismPrimary; opacity: cell.marked ? 1 : 0 }
                }
                Rectangle { visible: cell.isSel; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 1 } width: 18; height: 2; radius: 1; color: Theme.signal }
                MouseArea { id: dayMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.focusIdx = cell.index; root.pick(cell.modelData) } }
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
