import QtQuick
import qs.services
import qs.components
import "../inkwell"

// NotesPlaceRow — a place of the Vault in the list: its name and how many notes it holds; a click opens it. A project can be renamed
// (the pen) and deleted (its notes go to Misc). The row with `field` makes a new project.
Item {
    id: row
    required property var it                     // NotesBoard: { place, head, count, open, own } or { field }
    required property var book
    property bool current: false
    property bool naming: false
    readonly property bool writes: !!row.it.field || row.naming
    readonly property int inset: row.it.own || row.it.field ? 18 : 0
    function keep() {
        if (name.text.trim() === "") return
        if (row.naming) { if (row.book.renamePlace(row.it.place, name.text)) row.naming = false; return }
        const id = row.book.addPlace(name.text)
        if (id === "") return
        name.text = ""
        if (row.book.place !== id) row.book.openPlace(id)
    }
    HoverHandler { id: over }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: !row.writes
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("%1, %2 notes").arg(row.it.head ?? "").arg(row.it.count ?? 0)
        Accessible.onPressAction: row.book.openPlace(row.it.place)
        onClicked: row.book.openPlace(row.it.place)
    }
    LineIcon {
        visible: !row.it.field
        x: row.inset + 3; anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13
        name: "chevron"
        rotation: row.it.open ? 0 : -90
        color: row.current ? Theme.signal : Theme.textSecondary
        Behavior on rotation { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    }
    NotesText {
        visible: !row.writes
        x: 32 + row.inset; anchors.verticalCenter: parent.verticalCenter
        width: count.x - x - 12
        font.pixelSize: Math.round(Theme.sizeLg * 1.4)
        text: row.it.head ?? ""
        color: row.it.open || row.current ? Theme.signal : Theme.text
        opacity: over.hovered || row.it.open || row.current ? 1 : 0.88
    }
    TextInput {
        id: name
        visible: row.writes
        x: 32 + row.inset; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - (row.naming ? 84 : 0)
        clip: true
        selectByMouse: true
        maximumLength: 40
        color: Theme.text
        selectionColor: Theme.signal
        selectedTextColor: Theme.base
        font { family: Theme.font; pixelSize: Math.round(Theme.sizeLg * (row.naming ? 1.4 : 1.25)); weight: Font.Light }
        cursorDelegate: Rectangle { width: 1.5; color: Theme.signal; visible: name.activeFocus }
        Accessible.role: Accessible.EditableText
        Accessible.name: row.naming ? qsTr("Name of the project") : qsTr("New project")
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) row.keep()
            else if (e.key === Qt.Key_Escape && row.naming) row.naming = false
            else if (e.key === Qt.Key_Escape && name.text !== "") name.text = ""
            else return
            e.accepted = true
        }
        NotesText { visible: name.text === ""; font: name.font; color: Theme.textSecondary; text: row.naming ? qsTr("Name of the project") : qsTr("New project"); Accessible.ignored: true }
    }
    Rectangle { visible: row.writes; x: name.x; y: name.y + name.height + 5; width: name.width; height: 1; color: Theme.text; opacity: name.activeFocus ? 0.44 : 0.15 }
    NotesText {
        id: count
        role: "sub"
        visible: !row.it.field && !tools.visible
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        font.features: Theme.fontFeatures
        text: row.it.count ?? ""
    }
    Row {
        id: tools
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        visible: !!row.it.own && (over.hovered || row.current || row.naming)
        InkwellButton { size: 34; activeFocusOnTab: false; icon: row.naming ? "close" : "pen"; label: row.naming ? qsTr("Keep the old name") : qsTr("Rename"); onPicked: { row.naming = !row.naming; if (row.naming) { name.text = row.it.head; name.forceActiveFocus(); name.selectAll() } } }
        InkwellButton { size: 34; activeFocusOnTab: false; icon: "bin"; label: qsTr("Delete, its notes go to Misc"); onPicked: row.book.dropPlace(row.it.place) }
    }
}
