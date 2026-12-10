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
        hovered: hit.containsMouse
        focused: root.activeFocus

        RowLayout {
            spacing: Theme.spaceXs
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

    MouseArea {
        id: hit
        anchors.fill: parent
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: StashService.toggle(root)
    }
}
