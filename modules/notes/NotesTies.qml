pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// NotesTies — under an open note: what it is joined to (a click opens it, Cut parts them), a line to join another one, and up to two
// notes it might belong with, each with the reason.
Item {
    id: ties
    required property var book
    property string selfId: ""
    property color ink: Theme.base
    readonly property var near: (ties.book.web.near[ties.selfId] ?? []).map(id => ties.book.item(id)).filter(n => n)
    readonly property var maybe: ties.book.web.guesses.filter(g => g[0] === ties.selfId || g[1] === ties.selfId)
        .map(g => ({ n: ties.book.item(g[0] === ties.selfId ? g[1] : g[0]), why: g[2] === "window" ? qsTr("same window") : g[2] === "names" ? qsTr("one names the other") : qsTr("both say %1").arg(g[3]) })).filter(g => g.n)
    property alias field: field
    signal opened(string id)
    signal joined(string id)
    signal parted(string id)
    implicitHeight: col.implicitHeight

    component Word: NotesText {
        id: word
        property string label: ""
        signal picked()
        role: "sub"
        anchors.verticalCenter: parent.verticalCenter
        color: area.containsMouse || word.activeFocus ? Theme.signal : Theme.textSecondary
        activeFocusOnTab: true
        Keys.onSpacePressed: word.picked()
        Keys.onReturnPressed: word.picked()
        MouseArea {
            id: area
            anchors { fill: parent; margins: -6 }
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: word.label
            Accessible.onPressAction: word.picked()
            onClicked: word.picked()
        }
    }
    component Line: Item {
        id: line
        required property var n
        property string side: ""
        property string act: ""
        signal acted()
        width: col.width; height: 32
        NotesText {
            id: name
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, right.x - 14)
            text: ties.book.title(line.n.id)
            color: nameArea.containsMouse ? Theme.signal : Theme.text
            MouseArea {
                id: nameArea
                anchors { fill: parent; topMargin: -5; bottomMargin: -5 }
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Link
                Accessible.name: name.text
                Accessible.onPressAction: ties.opened(line.n.id)
                onClicked: ties.opened(line.n.id)
            }
        }
        Row {
            id: right
            anchors.right: parent.right
            height: parent.height
            spacing: 16
            NotesText { role: "sub"; anchors.verticalCenter: parent.verticalCenter; text: line.side; width: Math.min(implicitWidth, line.width * 0.4) }
            Word { text: line.act; label: line.act + ": " + name.text; onPicked: line.acted() }
        }
    }
    Column {
        id: col
        width: parent.width
        NotesText { role: "sub"; height: 28; verticalAlignment: Text.AlignVCenter; text: ties.near.length ? qsTr("Joined to") : qsTr("Not joined to anything yet") }
        Repeater { model: ties.near; Line { required property var modelData; n: modelData; side: NotesVault.nameOf(NotesVault.placeOf(modelData.id)); act: qsTr("Cut"); onActed: ties.parted(modelData.id) } }
        Item {
            width: parent.width; height: 40
            z: 2
            TextInput {
                id: field
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                clip: true
                selectByMouse: true
                color: Theme.text
                selectionColor: Theme.signal
                selectedTextColor: Theme.base
                font { family: Theme.font; pixelSize: Math.round(Theme.sizeLg * 1.17); weight: Font.Light }
                cursorDelegate: Rectangle { width: 1.5; color: Theme.signal; visible: field.activeFocus }
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Join another note")
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape && field.text !== "") { field.text = ""; e.accepted = true } else if (pick.key(e)) e.accepted = true
                }
                NotesText { visible: field.text === ""; font: field.font; color: Theme.textSecondary; text: qsTr("Join another note"); Accessible.ignored: true }
            }
            Rectangle { y: parent.height - 3; width: parent.width; height: 1; color: Theme.text; opacity: field.activeFocus ? 0.44 : 0.15 }
            NotesPick {
                id: pick
                visible: options.length > 0
                ink: ties.ink
                y: -height - 2                   // over the line: the page ends below it
                options: {
                    const q = field.text.trim().toLowerCase()
                    return q === "" ? [] : ties.book.web.nodes.filter(n => n.id !== ties.selfId && !ties.near.some(x => x.id === n.id) && n.text.toLowerCase().indexOf(q) >= 0).slice(0, 6)
                }
                onChosen: id => { field.text = ""; ties.joined(id) }
            }
        }
        NotesText { visible: ties.maybe.length > 0; role: "sub"; height: visible ? 34 : 0; verticalAlignment: Text.AlignBottom; text: qsTr("Might belong with") }
        Repeater { model: ties.maybe; Line { required property var modelData; n: modelData.n; side: modelData.why; act: qsTr("Join"); onActed: ties.joined(modelData.n.id) } }
    }
}
