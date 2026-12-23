import QtQuick
import QtQuick.Layouts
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

    BarWell {
        id: well
        mod: root
        active: StashService.opened && StashService.anchorModule === root
        hovered: hit.containsMouse || drop.containsDrag
        focused: root.activeFocus

        RowLayout {
            spacing: 4
            Item {
                implicitWidth: 14
                implicitHeight: 14
                LineIcon { name: "stash"; width: 14; height: 14; color: Theme.text }
            }
            BarLabel {
                visible: !root.vertical && root.density !== "icon"
                text: String(StashService.items.length)
                baseColor: Theme.text
                font.pixelSize: Theme.sizeSm
            }
        }
    }

    Component.onCompleted: StashService.registerModule(root)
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
