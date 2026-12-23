import QtQuick
import qs.services
import qs.components

// InkwellTabs — the top row: the lists the wheel can hold, and search. The chosen one is underlined with a brush stroke.
Item {
    id: tabs
    required property var host
    readonly property var kinds: [
        { k: "queue", t: qsTr("Up next") }, { k: "lists", t: qsTr("Playlists") }, { k: "songs", t: qsTr("Songs") },
        { k: "favs", t: qsTr("Favourites") }, { k: "artist", t: qsTr("Artist") }, { k: "lyrics", t: qsTr("Lyrics") }]
    property alias field: field

    Flickable {                                           // slides sideways on a narrow screen
        id: strip
        visible: !tabs.host.finding
        anchors { left: parent.left; right: tools.left; top: parent.top; bottom: parent.bottom; rightMargin: 4 }
        contentWidth: row.width
        clip: contentWidth > width
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        Row {
            id: row
            height: strip.height
            Repeater {
                model: tabs.kinds
                Item {
                    id: tab
                    required property var modelData
                    readonly property bool now: tabs.host.tab === tab.modelData.k
                    onNowChanged: if (tab.now) strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, tab.x - 40))
                    width: name.implicitWidth + 18
                    height: row.height
                    activeFocusOnTab: visible
                    Accessible.role: Accessible.PageTab
                    Accessible.name: tab.modelData.t
                    Accessible.selected: tab.now
                    Accessible.onPressAction: tabs.host.setTab(tab.modelData.k)
                    Keys.onSpacePressed: tabs.host.setTab(tab.modelData.k)
                    Keys.onReturnPressed: tabs.host.setTab(tab.modelData.k)
                    Text {
                        id: name
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: tab.modelData.t
                        color: tab.now || area.containsMouse || tab.activeFocus ? Theme.text : Theme.textSecondary
                        font.family: Theme.font
                        font.pixelSize: InkwellState.textMain
                        font.weight: tab.now ? Font.DemiBold : Font.Normal
                    }
                    Rectangle { anchors.fill: parent; anchors.margins: 6; color: "transparent"; radius: Theme.corner(6); border.width: tab.activeFocus ? 2 : 0; border.color: Theme.signal }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tabs.host.setTab(tab.modelData.k) }
                    InkwellStroke { visible: tab.now; x: 9; width: parent.width - 18; y: parent.height - 12 }
                }
            }
        }
    }
    Rectangle {
        visible: tabs.host.finding
        anchors { left: parent.left; right: tools.left; verticalCenter: parent.verticalCenter; rightMargin: 6 }
        height: 34
        radius: Theme.corner(8)
        color: Theme.base
        border.width: field.activeFocus ? 2 : 1
        border.color: field.activeFocus ? Theme.signal : Theme.hairline
        TextInput {
            id: field
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.signal
            font.family: Theme.font
            font.pixelSize: InkwellState.textMain
            clip: true
            activeFocusOnTab: tabs.host.finding
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Find a song, artist or album")
            onTextChanged: tabs.host.query = field.text
            Keys.onPressed: e => tabs.host.fieldKey(e)
        }
        Text {
            anchors.fill: field
            verticalAlignment: Text.AlignVCenter
            visible: field.text === ""
            text: qsTr("Song, artist or album")
            color: Theme.textSecondary
            font: field.font
            Accessible.ignored: true
        }
    }
    Row {
        id: tools
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        InkwellButton { icon: tabs.host.finding ? "close" : "lens"; label: tabs.host.finding ? qsTr("Close search") : qsTr("Find a song"); visible: MpdService.isMpd || tabs.host.finding; onPicked: tabs.host.find(!tabs.host.finding) }
        InkwellButton { icon: "minus"; visible: !tabs.host.finding; label: qsTr("Close the player"); onPicked: tabs.host.fold() }
    }
}
