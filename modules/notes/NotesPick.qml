pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// NotesPick — a short list of names under (or over) a field: notes to join, places to move to. The field keeps the keyboard and hands
// its keys to key(); a click picks too.
Rectangle {
    id: pick
    property var options: []                     // [{ id, text }]
    property int cur: 0
    property color ink: Theme.base
    signal chosen(string id)
    readonly property bool open: pick.visible && pick.options.length > 0
    onOptionsChanged: pick.cur = 0
    width: 280
    height: col.height + 12
    color: pick.ink
    border.width: 1
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
    radius: Theme.corner(4)
    function key(e) {                            // -> true when taken
        if (!pick.open) return false
        const n = pick.options.length
        if (e.key === Qt.Key_Down) pick.cur = (pick.cur + 1) % n
        else if (e.key === Qt.Key_Up) pick.cur = (pick.cur + n - 1) % n
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Tab) pick.chosen(pick.options[pick.cur].id)
        else return false
        return true
    }
    Column {
        id: col
        y: 6
        width: parent.width
        Repeater {
            model: pick.options
            Item {
                id: one
                required property var modelData
                required property int index
                width: col.width; height: 32
                NotesText {
                    anchors { left: parent.left; right: parent.right; margins: 12; verticalCenter: parent.verticalCenter }
                    text: one.modelData.text
                    color: one.index === pick.cur ? Theme.signal : Theme.text
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: pick.cur = one.index
                    onClicked: pick.chosen(one.modelData.id)
                    Accessible.role: Accessible.ListItem
                    Accessible.name: one.modelData.text
                    Accessible.onPressAction: pick.chosen(one.modelData.id)
                }
            }
        }
    }
}
