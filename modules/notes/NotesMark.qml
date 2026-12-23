import QtQuick
import qs.services
import qs.components

// NotesMark — the round mark of the quick note: lines for a note, a ring for a to-do, the date for a day, a clock for a time.
Item {
    id: mark
    property bool todo: false
    property int date: 0                         // 1..31, 0 = no day
    property string clock: ""                    // "14:30"
    readonly property var hm: mark.clock === "" ? [0, 0] : mark.clock.split(":").map(Number)
    signal picked()
    width: 64; height: 64
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.isLight ? Theme.base : Qt.darker(Theme.base, 1.7)
        border.width: 1.5
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, area.containsMouse ? 0.62 : 0.4)
    }
    LineIcon { visible: mark.clock === "" && mark.date === 0; anchors.centerIn: parent; width: 25; height: 25; name: mark.todo ? "ring" : "lines"; color: Theme.text }
    NotesText { visible: mark.clock === "" && mark.date > 0; anchors.centerIn: parent; text: mark.date; font.pixelSize: Math.round(Theme.sizeXl * 1.2) }
    Item {
        visible: mark.clock !== ""
        anchors.fill: parent
        Repeater { model: 4; Item { required property int index; anchors.fill: parent; rotation: index * 90; Rectangle { x: parent.width / 2 - 1; y: 7; width: 2; height: 2; radius: 1; color: Theme.textSecondary } } }
        NotesHand { height: 12; width: 2; angle: (mark.hm[0] % 12) * 30 + mark.hm[1] / 2 }
        NotesHand { height: 20; angle: mark.hm[1] * 6 }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: mark.picked()
        Accessible.role: Accessible.Button
        Accessible.name: mark.todo ? qsTr("To-do. Make it a note") : qsTr("Note. Make it a to-do")
        Accessible.onPressAction: mark.picked()
    }
}
