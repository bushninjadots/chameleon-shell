import QtQuick
import qs.services
import qs.components
import "../inkwell"

// NotesRow — one row of the page's list: a group's name, or an item: its sign (a to-do's ring ticks it), its words, a second line,
// and its time; or a place of the Vault (NotesPlaceRow). Pointed at or selected, three dots take the time's place; behind them: pin, note or to-do, delete.
Item {
    id: row
    required property string modelData           // the row's key
    required property int index
    required property var book
    property bool current: false                 // the keyboard is on it
    property bool chosen: false                  // open beside the list
    property bool away: false                    // its words are still on their way here
    readonly property var it: row.book.byKey[row.modelData] ?? row._last
    property var _last: ({ key: "", head: " " }) // a row on its way out keeps its words
    readonly property var n: row.it.n ?? null
    readonly property bool todo: !!row.n && row.n.kind === "todo"
    readonly property bool menu: row.n !== null && row.book.menuKey === row.modelData
    readonly property bool hot: over.hovered || row.current || row.menu
    readonly property Item words: main
    signal ticked()
    signal opened()
    signal dropped()
    onItChanged: if (row.it.key !== "") row._last = row.it
    readonly property bool placed: !!row.it.place || !!row.it.field
    readonly property int deep: row.it.deep ? 18 : 0
    height: row.n ? Math.max(44, body.height) : row.placed ? 46 : 32
    Accessible.role: Accessible.ListItem
    Accessible.name: row.n ? row.n.text : row.it.head ?? ""
    HoverHandler { id: over; enabled: row.n !== null }

    NotesText {
        visible: !row.n && !row.placed
        role: "sub"
        x: 32; anchors.bottom: parent.bottom
        text: row.it.head ?? ""
    }
    Loader {
        anchors.fill: parent
        active: row.placed
        sourceComponent: NotesPlaceRow { it: row.it; book: row.book; current: row.current }
    }
    MouseArea { anchors.fill: parent; enabled: row.n !== null; cursorShape: row.it.open ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (row.it.open) row.opened() }
    Item {
        id: sign
        visible: row.n !== null
        x: row.deep
        width: 22; height: 44
        LineIcon {
            anchors.centerIn: parent
            width: 17; height: 17
            name: row.todo ? (row.n.done ? "ringDone" : "ring") : row.n && row.n.pinned ? "pin" : "lines"
            color: row.current || row.chosen || ringArea.containsMouse ? Theme.signal : Theme.textSecondary
        }
        MouseArea {
            id: ringArea
            anchors.fill: parent; anchors.leftMargin: -6; anchors.rightMargin: -6
            enabled: row.todo
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.ticked()
            Accessible.role: Accessible.CheckBox
            Accessible.name: row.n && row.n.done ? qsTr("Not done after all") : qsTr("Done")
            Accessible.onPressAction: row.ticked()
        }
    }
    Item {
        id: body
        visible: row.n !== null
        x: 32 + row.deep
        width: row.width - x - (row.menu ? tools.width : Math.max(28, time.implicitWidth + 12))
        height: main.implicitHeight + (small.visible ? small.implicitHeight : 0) + 20
        opacity: row.away ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(row.away ? 0 : 140) } }
        NotesText {
            id: main
            y: 10
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 4
            lineHeight: 1.15
            text: row.n ? row.n.text : ""
            color: row.todo && row.n.done && !row.hot ? Theme.textSecondary : Theme.text
            opacity: row.hot || row.chosen || (row.todo && row.n.done) ? 1 : 0.88
        }
        NotesText {
            id: small
            visible: text !== ""
            role: "sub"
            y: main.y + main.implicitHeight
            width: parent.width
            text: row.it.sub ?? ""
        }
    }
    NotesText {
        id: time
        visible: row.n !== null
        role: "sub"
        anchors.right: parent.right
        y: 13
        text: row.it.right ?? ""
        font.features: Theme.fontFeatures
        opacity: row.hot || row.away ? 0 : 1
    }
    Row {
        id: tools
        anchors.right: parent.right
        visible: row.n !== null && row.hot
        height: 44
        InkwellButton { visible: row.menu && !row.n.time; size: 34; anchors.verticalCenter: parent.verticalCenter; activeFocusOnTab: false; icon: "pin"; on: !!row.n && row.n.pinned; label: row.n && row.n.pinned ? qsTr("Unpin") : qsTr("Pin to the top"); onPicked: row.book.pin(row.n.id) }
        InkwellButton { visible: row.menu && !row.n.time; size: 34; anchors.verticalCenter: parent.verticalCenter; activeFocusOnTab: false; icon: row.todo ? "lines" : "ring"; label: row.todo ? qsTr("Make it a note") : qsTr("Make it a to-do"); onPicked: row.book.swapKind(row.n.id) }
        InkwellButton { visible: row.menu; size: 34; anchors.verticalCenter: parent.verticalCenter; activeFocusOnTab: false; icon: "bin"; label: qsTr("Delete"); onPicked: row.dropped() }
        InkwellButton { size: 34; anchors.verticalCenter: parent.verticalCenter; activeFocusOnTab: false; icon: row.menu ? "close" : "dots"; label: row.menu ? "" : qsTr("Pin, change or delete"); onPicked: row.book.menuKey = row.menu ? "" : row.modelData }
    }
}
