import QtQuick
import qs.components
import qs.services

Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Stash Box, %1 items").arg(StashService.items.length)
    Accessible.onPressAction: if (!Ui.editMode) StashService.toggle(root)
    Keys.onSpacePressed: if (!Ui.editMode) StashService.toggle(root)
    Keys.onReturnPressed: if (!Ui.editMode) StashService.toggle(root)

    tip: (StashService.items.length === 1 ? qsTr("Stash Box, 1 item") : StashService.items.length > 1 ? qsTr("Stash Box, %1 items").arg(StashService.items.length) : qsTr("Stash Box, empty"))
        + qsTr(" · drop files here to keep them")

    BarWell {
        id: well
        mod: root
        active: StashService.opened && StashService.anchorModule === root
        hovered: hit.containsMouse || drop.containsDrag
        pressed: hit.pressed
        focused: root.activeFocus

        Grid {
            readonly property bool counted: StashService.items.length > 0 && root.density !== "icon"
            columns: root.vertical || !counted ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon { name: "stash"; width: 14; height: 14; color: Theme.text }
            BarLabel {
                visible: parent.counted
                text: String(StashService.items.length)
                baseColor: Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
            }
        }
    }

    onPlacedChanged: placed ? StashService.registerModule(root) : StashService.unregisterModule(root)
    Component.onDestruction: StashService.unregisterModule(root)

    // a drop on the button is saved; resting there with something opens the drawer
    DropArea {
        id: drop
        anchors.fill: parent
        enabled: !Ui.editMode
        onEntered: event => { event.accepted = StashService.accepts(event) }
        onDropped: event => {
            const p = root.mapToItem(root.bar.contentItem, event.x, event.y)
            StashService.drop(event, false, { screen: root.bar.screen.name, x: root.bar.screenOriginX + p.x, y: root.bar.screenOriginY + p.y })
        }
        Timer { interval: 450; running: drop.containsDrag; onTriggered: if (!StashService.opened) StashService.show(root) }
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: StashService.toggle(root)
    }
}
