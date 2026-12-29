import QtQuick
import qs.services
import qs.components

// TabRail — the player's five pages as plain words. Roving focus: only the page that is open is in the Tab order; ← / →
// move between them.
Item {
    id: rail
    required property var host
    readonly property var tabs: [qsTr("Lyrics"), qsTr("Queue"), qsTr("Playlists"), qsTr("Album"), qsTr("Artist")]
    implicitHeight: row.height
    Row {
        id: row
        spacing: Math.max(8, Math.round((rail.width - words) / (rail.tabs.length - 1)))
        readonly property real words: { let w = 0; for (let i = 0; i < rep.count; i++) w += rep.itemAt(i)?.width ?? 0; return w }
        Repeater {
            id: rep
            model: rail.tabs
            Text {
                id: word
                required property string modelData
                required property int index
                readonly property bool on: rail.host.tab === index
                text: modelData
                color: on || area.containsMouse || activeFocus ? rail.host.ink : rail.host.soft
                font { family: Theme.font; pixelSize: rail.host.tRow }
                Behavior on color { ColorAnimation { duration: Theme.animMs(200) } }
                activeFocusOnTab: on
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData
                Accessible.selected: on
                Accessible.onPressAction: rail.host.setTab(index)
                function go(by) { rail.host.setTab((index + rail.tabs.length + by) % rail.tabs.length); rep.itemAt(rail.host.tab).forceActiveFocus() }
                Keys.onLeftPressed: e => { word.go(-1); e.accepted = true }
                Keys.onRightPressed: e => { word.go(1); e.accepted = true }
                FocusRing { shown: word.activeFocus; controlRadius: Theme.corner(3) }
                Rectangle { anchors { top: parent.bottom; topMargin: 4 } width: parent.width; height: 1; color: rail.host.ink; opacity: word.on ? 0.8 : 0; Behavior on opacity { NumberAnimation { duration: Theme.animMs(200) } } }
                MouseArea { id: area; anchors { fill: parent; margins: -8 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rail.host.setTab(word.index) }
            }
        }
    }
}
