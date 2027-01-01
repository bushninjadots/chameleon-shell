import QtQuick
import qs.services
import qs.modules.bento
import "StashPlacement.js" as Placement

// StashTile — one entry of the Stash: its picture and its name. A click selects it (its actions show under the grid), a double
// click opens it, dragging takes it to another window. Empty while its ink is on the way (StashService.arriving).
Item {
    id: root
    required property var modelData
    required property int index
    property bool selected: false
    property bool ringed: false             // keyboard focus
    signal picked()
    signal opened()
    readonly property bool away: StashService.arriving[root.modelData.id] === true || cargo.out

    Accessible.role: Accessible.ListItem
    Accessible.name: root.modelData.name
    Accessible.description: qsTr("Drag it into another window, or select it for more")
    Accessible.selected: root.selected
    Accessible.onPressAction: root.picked()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Theme.corner(8)
        color: root.selected || hover.hovered ? Theme.surface : "transparent"
        border.width: root.selected || root.ringed ? 1 : 0
        border.color: Theme.signal
    }
    Item {
        id: cargo
        property bool out: false            // being dragged
        property var shot: null             // keeps the drag picture alive
        x: Placement.TILE.pad; y: Placement.TILE.pad
        width: root.width - 2 * Placement.TILE.pad
        height: Placement.TILE.picture
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.mimeData: root.modelData.kind === "text" ? { "text/plain": root.modelData.value } : { "text/uri-list": root.modelData.value + "\r\n" }
        Drag.imageSource: cargo.shot ? cargo.shot.url : ""
        Drag.hotSpot: Qt.point(face.width / 2, face.height / 2)
        Drag.active: drag.active
        Drag.onDragStarted: { StashService.draggingOut = true; cargo.out = true }
        Drag.onDragFinished: action => {
            StashService.draggingOut = false
            StashService.draggedOut(root.modelData, action !== Qt.IgnoreAction)
            cargo.out = false
            drag.enabled = false            // the button's release went to the other window
            Qt.callLater(() => { drag.enabled = true })
        }
        StashFace {
            id: face
            anchors.fill: parent
            entry: root.modelData
            opacity: root.away ? 0 : 1
        }
    }
    BentoLabel {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 8; rightMargin: 8; bottomMargin: 4 }
        text: root.modelData.name
        color: root.selected ? Theme.text : Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    PointHandler { onActiveChanged: if (active && !cargo.out) face.grabToImage(result => { cargo.shot = result }) }
    DragHandler { id: drag; target: null }
    TapHandler {
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onTapped: (point, button) => { root.picked(); if (button === Qt.LeftButton && tapCount === 2) root.opened() }
    }
}
