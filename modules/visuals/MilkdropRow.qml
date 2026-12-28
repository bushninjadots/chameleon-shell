import QtQuick
import qs.services
import qs.modules.inkwell

// MilkdropRow — one preset in the list: its name, its folder and its star.
Item {
    id: row
    required property var modelData
    property bool chosen: false                  // the keyboard is on it
    readonly property bool now: Milkdrop.current === modelData.path
    readonly property bool liked: Milkdrop.liked(modelData.path)
    height: 36
    Accessible.role: Accessible.ListItem
    Accessible.name: row.modelData.name + ", " + row.modelData.folder
    Accessible.selected: row.now
    Accessible.onPressAction: Milkdrop.play(row.modelData.path)
    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(6)
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, row.now ? 0.12 : area.containsMouse ? 0.07 : 0)
        border.width: row.chosen ? 2 : 0
        border.color: Theme.signal
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.ignored: true; onClicked: Milkdrop.play(row.modelData.path) }
    Text {
        anchors { left: parent.left; leftMargin: 12; right: folder.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: row.modelData.name
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: InkwellState.textSub
        font.bold: row.now
        Accessible.ignored: true
    }
    Text {
        id: folder
        anchors { right: star.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
        textFormat: Text.PlainText
        text: row.modelData.folder
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: InkwellState.textSub
        Accessible.ignored: true
    }
    InkwellButton {
        id: star
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        size: 34
        icon: "star"
        on: row.liked
        solid: row.liked
        activeFocusOnTab: false
        label: row.liked ? qsTr("Take out of the favourites") : qsTr("Add to the favourites")
        onPicked: Milkdrop.like(row.modelData.path)
    }
}
